import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createAdminClient } from "../_shared/supabase.ts";

interface SendOtpRequest {
  recipient: string; // email or E.164 phone number (+222...)
  channel: "EMAIL" | "SMS";
  purpose: "SIGNUP" | "RESET_PASSWORD" | "LOGIN";
  user_id?: string;
}

const OTP_TTL_MINUTES = 3; // FR-CM-01: valid for 3 minutes
const COOLDOWN_SECONDS = 60;
const MAX_REQUESTS_PER_HOUR = 5;

function generateSixDigitOtp(): string {
  const bytes = new Uint32Array(1);
  crypto.getRandomValues(bytes);
  return String(bytes[0] % 1_000_000).padStart(6, "0");
}

async function hashOtp(recipient: string, purpose: string, code: string): Promise<string> {
  const pepper = Deno.env.get("OTP_PEPPER") ?? "";
  const payload = `${recipient.trim().toLowerCase()}|${purpose}|${code}|${pepper}`;
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(payload));
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function sendViaBrevoEmail(recipient: string, code: string, purpose: string) {
  const brevoKey = Deno.env.get("BREVO_API_KEY");
  const senderEmail = Deno.env.get("BREVO_SENDER_EMAIL") ?? "no-reply@ayargold.mr";
  const senderName = Deno.env.get("BREVO_SENDER_NAME") ?? "عيار الذهب - Ayar Gold";

  if (!brevoKey) throw new Error("Missing BREVO_API_KEY");

  const purposeLabel =
    purpose === "SIGNUP"
      ? "تأكيد إنشاء حسابك"
      : purpose === "RESET_PASSWORD"
      ? "استعادة كلمة المرور"
      : "تسجيل الدخول الآمن";

  const res = await fetch("https://api.brevo.com/v3/smtp/email", {
    method: "POST",
    headers: {
      "api-key": brevoKey,
      "Content-Type": "application/json",
      Accept: "application/json",
    },
    body: JSON.stringify({
      sender: { name: senderName, email: senderEmail },
      to: [{ email: recipient }],
      subject: `رمز التحقق الخاص بك في عيار الذهب: ${code}`,
      htmlContent: `
        <div dir="rtl" style="font-family: Tahoma, Arial, sans-serif; background:#121212; color:#F8F9FA; padding:24px; border-radius:12px;">
          <h2 style="color:#D4AF37; margin-top:0;">عيار الذهب — Ayar Gold</h2>
          <p>مرحباً بك، رمز التحقق الخاص بـ <strong>${purposeLabel}</strong> هو:</p>
          <div style="font-size:32px; letter-spacing:8px; font-weight:bold; color:#D4AF37; background:#1E1E1E; padding:16px; text-align:center; border-radius:8px; margin:16px 0;">
            ${code}
          </div>
          <p style="color:#BBBBBB; font-size:13px;">
            هذا الرمز صالح لمدة ${OTP_TTL_MINUTES} دقائق فقط. لا تشارك هذا الرمز مع أي شخص.
          </p>
        </div>
      `,
    }),
  });

  if (!res.ok) {
    const detail = await res.text();
    throw new Error(`Brevo Email error (${res.status}): ${detail}`);
  }
}

async function sendViaBrevoSms(recipient: string, code: string) {
  const brevoKey = Deno.env.get("BREVO_API_KEY");
  const smsSender = Deno.env.get("BREVO_SMS_SENDER") ?? "AyarGold";

  if (!brevoKey) throw new Error("Missing BREVO_API_KEY");

  const res = await fetch("https://api.brevo.com/v3/transactionalSMS/sms", {
    method: "POST",
    headers: {
      "api-key": brevoKey,
      "Content-Type": "application/json",
      Accept: "application/json",
    },
    body: JSON.stringify({
      sender: smsSender,
      recipient,
      content: `Ayar Gold: رمز التحقق الخاص بك هو ${code} (صالح لمدة ${OTP_TTL_MINUTES} دقائق).`,
      type: "transactional",
    }),
  });

  if (!res.ok) {
    const detail = await res.text();
    throw new Error(`Brevo SMS error (${res.status}): ${detail}`);
  }
}

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const body = (await req.json()) as Partial<SendOtpRequest>;
    const recipient = body.recipient?.trim();
    const channel = body.channel;
    const purpose = body.purpose;

    if (!recipient || !channel || !purpose) {
      return jsonResponse({ error: "recipient, channel, and purpose are required" }, 400);
    }
    if (channel !== "EMAIL" && channel !== "SMS") {
      return jsonResponse({ error: "channel must be EMAIL or SMS" }, 400);
    }
    if (!["SIGNUP", "RESET_PASSWORD", "LOGIN"].includes(purpose)) {
      return jsonResponse({ error: "Invalid purpose" }, 400);
    }

    const supabaseAdmin = createAdminClient();
    const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();

    // Rate limiting check (SRS 4.2)
    const { data: recentOtps, error: fetchError } = await supabaseAdmin
      .from("otp_verifications")
      .select("created_at")
      .eq("recipient", recipient.toLowerCase())
      .eq("purpose", purpose)
      .gte("created_at", oneHourAgo)
      .order("created_at", { ascending: false });

    if (fetchError) {
      return jsonResponse({ error: "Rate limit check failed" }, 500);
    }

    if (recentOtps && recentOtps.length >= MAX_REQUESTS_PER_HOUR) {
      return jsonResponse(
        { error: "تم تجاوز الحد الأقصى لطلبات رمز التحقق، يرجى المحاولة لاحقاً." },
        429,
      );
    }

    if (recentOtps && recentOtps.length > 0) {
      const lastSentMs = new Date(recentOtps[0].created_at).getTime();
      const elapsedSec = Math.floor((Date.now() - lastSentMs) / 1000);
      if (elapsedSec < COOLDOWN_SECONDS) {
        return jsonResponse(
          {
            error: "يرجى الانتظار قبل طلب رمز جديد.",
            retry_after_seconds: COOLDOWN_SECONDS - elapsedSec,
          },
          429,
        );
      }
    }

    const code = generateSixDigitOtp();
    const codeHash = await hashOtp(recipient, purpose, code);
    const expiresAt = new Date(Date.now() + OTP_TTL_MINUTES * 60 * 1000).toISOString();

    // Store hashed OTP
    const { error: insertError } = await supabaseAdmin
      .from("otp_verifications")
      .insert({
        user_id: body.user_id ?? null,
        recipient: recipient.toLowerCase(),
        channel,
        purpose,
        code_hash: codeHash,
        expires_at: expiresAt,
      });

    if (insertError) {
      return jsonResponse({ error: "Failed to store OTP", detail: insertError.message }, 500);
    }

    if (channel === "EMAIL") {
      await sendViaBrevoEmail(recipient, code, purpose);
    } else {
      await sendViaBrevoSms(recipient, code);
    }

    return jsonResponse({
      ok: true,
      expires_in_seconds: OTP_TTL_MINUTES * 60,
    });
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    return jsonResponse({ error: "Failed to send OTP", detail: message }, 500);
  }
});
