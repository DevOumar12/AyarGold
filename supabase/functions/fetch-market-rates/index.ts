import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createAdminClient } from "../_shared/supabase.ts";

/**
 * FR-IN-01 & FR-IN-02:
 * Fetches global XAU/USD from GoldAPI.io and USD/MRU from ExchangeRate-API,
 * stores the snapshot in public.market_rates (where base_22k_mru is computed),
 * and keeps all third-party API keys strictly on the server (SRS Section 2.5).
 */
Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  try {
    // Allow either pg_cron (via x-cron-secret) or an authenticated merchant
    const cronSecret = Deno.env.get("CRON_SECRET");
    const reqCronSecret = req.headers.get("x-cron-secret");
    const authHeader = req.headers.get("Authorization");

    const isCronAuthorized = Boolean(
      cronSecret && reqCronSecret && reqCronSecret === cronSecret,
    );

    const supabaseAdmin = createAdminClient();

    if (!isCronAuthorized) {
      if (!authHeader?.startsWith("Bearer ")) {
        return jsonResponse({ error: "Unauthorized" }, 401);
      }
      const token = authHeader.replace("Bearer ", "");
      const { data: userData, error: authError } = await supabaseAdmin.auth.getUser(token);
      if (authError || !userData.user) {
        return jsonResponse({ error: "Invalid or expired token" }, 401);
      }
    }

    const goldApiKey = Deno.env.get("GOLDAPI_KEY");
    const exchangeRateKey = Deno.env.get("EXCHANGERATE_API_KEY");

    if (!goldApiKey || !exchangeRateKey) {
      return jsonResponse(
        { error: "Server configuration missing GOLDAPI_KEY or EXCHANGERATE_API_KEY" },
        500,
      );
    }

    // Fetch both APIs in parallel (with automatic free fallback if GoldAPI.io monthly quota is exceeded)
    const [goldRes, fxRes] = await Promise.all([
      goldApiKey
        ? fetch("https://www.goldapi.io/api/XAU/USD", {
            headers: {
              "x-access-token": goldApiKey,
              "Content-Type": "application/json",
            },
          })
        : Promise.resolve(new Response(null, { status: 403 })),
      fetch(`https://v6.exchangerate-api.com/v6/${exchangeRateKey}/latest/USD`),
    ]);

    let xauUsd = NaN;
    let rateSource = "GoldAPI.io";

    if (goldRes.ok) {
      const goldJson = await goldRes.json();
      xauUsd = Number(goldJson?.price);
    }

    if (!Number.isFinite(xauUsd) || xauUsd <= 0) {
      const fallbackRes = await fetch("https://api.gold-api.com/price/XAU");
      if (!fallbackRes.ok) {
        const detail = await fallbackRes.text();
        return jsonResponse(
          { error: "Failed to fetch live gold price", status: fallbackRes.status, detail },
          502,
        );
      }
      const fallbackJson = await fallbackRes.json();
      xauUsd = Number(fallbackJson?.price);
      rateSource = "Gold-API";
    }

    if (!fxRes.ok) {
      const detail = await fxRes.text();
      return jsonResponse(
        { error: "Failed to fetch ExchangeRate-API", status: fxRes.status, detail },
        502,
      );
    }

    const fxJson = await fxRes.json();
    const usdToMru = Number(fxJson?.conversion_rates?.MRU);

    if (!Number.isFinite(xauUsd) || xauUsd <= 0) {
      return jsonResponse({ error: "Invalid XAU/USD price" }, 502);
    }
    if (!Number.isFinite(usdToMru) || usdToMru <= 0) {
      return jsonResponse({ error: "Invalid USD/MRU rate from ExchangeRate-API" }, 502);
    }

    const { data: inserted, error: insertError } = await supabaseAdmin
      .from("market_rates")
      .insert({
        xau_usd: xauUsd,
        usd_to_mru: usdToMru,
        source: rateSource,
      })
      .select("id, xau_usd, usd_to_mru, base_22k_mru, source, updated_at")
      .single();

    if (insertError) {
      return jsonResponse({ error: "Database insert failed", detail: insertError.message }, 500);
    }

    return jsonResponse({ ok: true, rate: inserted }, 200);
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    return jsonResponse({ error: "Unexpected error", detail: message }, 500);
  }
});
