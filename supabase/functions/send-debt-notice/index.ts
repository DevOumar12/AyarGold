import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createUserClient } from "../_shared/supabase.ts";

interface DebtNoticeRequest {
  customer_id: string;
  channel: "EMAIL" | "SMS";
  recipient: string;
  note?: string;
}

/**
 * FR-IN-03 & UC-7:
 * Authenticated endpoint allowing a merchant to send a debt balance notice
 * to one of their own customers via Brevo API.
 * Uses the caller's JWT so RLS enforces merchant ownership automatically.
 */
Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const body = (await req.json()) as Partial<DebtNoticeRequest>;
    if (!body.customer_id || !body.channel || !body.recipient?.trim()) {
      return jsonResponse({ error: "customer_id, channel, and recipient are required" }, 400);
    }

    const supabaseUser = createUserClient(authHeader);

    const { data: userData, error: userError } = await supabaseUser.auth.getUser();
    if (userError || !userData.user) {
      return jsonResponse({ error: "Invalid token" }, 401);
    }

    // Fetch merchant settings & customer record under RLS
    const [{ data: merchant, error: mErr }, { data: customer, error: cErr }] =
      await Promise.all([
        supabaseUser
          .from("merchants")
          .select("shop_name, owner_name, currency_type")
          .eq("id", userData.user.id)
          .single(),
        supabaseUser
          .from("customers")
          .select("id, full_name, balance_mru")
          .eq("id", body.customer_id)
          .single(),
      ]);

    if (mErr || !merchant) {
      return jsonResponse({ error: "Merchant profile not found" }, 404);
    }
    if (cErr || !customer) {
      return jsonResponse({ error: "Customer not found" }, 404);
    }

    const brevoKey = Deno.env.get("BREVO_API_KEY");
    if (!brevoKey) {
      return jsonResponse({ error: "Missing BREVO_API_KEY" }, 500);
    }

    const isOldOuguiya = merchant.currency_type === "MRO";
    const balanceNum = Number(customer.balance_mru) * (isOldOuguiya ? 10 : 1);
    const currencyLabel = isOldOuguiya ? "أوقية قديمة (MRO)" : "أوقية جديدة (MRU)";
    const formattedBalance = balanceNum.toLocaleString("en-US", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    });
    const shopTitle = merchant.shop_name || "محل عيار الذهب";

    if (body.channel === "EMAIL") {
      const senderEmail = Deno.env.get("BREVO_SENDER_EMAIL") ?? "no-reply@ayargold.mr";
      const res = await fetch("https://api.brevo.com/v3/smtp/email", {
        method: "POST",
        headers: {
          "api-key": brevoKey,
          "Content-Type": "application/json",
          Accept: "application/json",
        },
        body: JSON.stringify({
          sender: { name: shopTitle, email: senderEmail },
          to: [{ email: body.recipient.trim(), name: customer.full_name }],
          subject: `كشف رصيد حسابك لدى ${shopTitle}`,
          htmlContent: `
            <div dir="rtl" style="font-family: Tahoma, Arial, sans-serif; background:#121212; color:#F8F9FA; padding:24px; border-radius:12px;">
              <h2 style="color:#D4AF37; margin-top:0;">${shopTitle}</h2>
              <p>السلام عليكم ورحمة الله وبركاته <strong>${customer.full_name}</strong>،</p>
              <p>نحيطكم علماً بأن رصيد حسابكم الحالي هو:</p>
              <div style="font-size:24px; font-weight:bold; color:#D4AF37; background:#1E1E1E; padding:14px; text-align:center; border-radius:8px; margin:16px 0;">
                ${formattedBalance} ${currencyLabel}
              </div>
              ${body.note ? `<p>ملاحظة: ${body.note}</p>` : ""}
              <p style="color:#BBBBBB; font-size:12px;">تم الإرسال عبر نظام عيار الذهب (Ayar Gold).</p>
            </div>
          `,
        }),
      });
      if (!res.ok) {
        return jsonResponse({ error: "Brevo email failed", detail: await res.text() }, 502);
      }
    } else {
      const smsSender = Deno.env.get("BREVO_SMS_SENDER") ?? "AyarGold";
      const res = await fetch("https://api.brevo.com/v3/transactionalSMS/sms", {
        method: "POST",
        headers: {
          "api-key": brevoKey,
          "Content-Type": "application/json",
          Accept: "application/json",
        },
        body: JSON.stringify({
          sender: smsSender,
          recipient: body.recipient.trim(),
          content: `${shopTitle}: رصيد حسابك الحالي هو ${formattedBalance} ${merchant.currency_type}.${body.note ? ` ${body.note}` : ""}`,
          type: "transactional",
        }),
      });
      if (!res.ok) {
        return jsonResponse({ error: "Brevo SMS failed", detail: await res.text() }, 502);
      }
    }

    return jsonResponse({ ok: true });
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    return jsonResponse({ error: "Failed to send debt notice", detail: message }, 500);
  }
});
