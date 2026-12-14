import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createAdminClient } from "../_shared/supabase.ts";

interface VerifyOtpRequest {
  recipient: string;
  purpose: "SIGNUP" | "RESET_PASSWORD" | "LOGIN";
  code: string;
}

async function hashOtp(recipient: string, purpose: string, code: string): Promise<string> {
  const pepper = Deno.env.get("OTP_PEPPER") ?? "";
  const payload = `${recipient.trim().toLowerCase()}|${purpose}|${code}|${pepper}`;
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(payload));
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

/**
 * Verifies a 6-digit OTP issued by send-otp.
 * Enforces max 3 attempts and 3-minute expiration (SRS Section 4.2 & FR-CM-01).
 */
Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const body = (await req.json()) as Partial<VerifyOtpRequest>;
    const recipient = body.recipient?.trim().toLowerCase();
    const purpose = body.purpose;
    const code = body.code?.trim();

    if (!recipient || !purpose || !code || !/^\d{6}$/.test(code)) {
      return jsonResponse({ error: "بيانات التحقق غير صالحة." }, 400);
    }

    const supabaseAdmin = createAdminClient();

    // Fetch the most recent active (unconsumed) OTP for this recipient + purpose
    const { data: otpRecord, error: fetchError } = await supabaseAdmin
      .from("otp_verifications")
      .select("id, user_id, code_hash, attempts, max_attempts, expires_at, consumed_at")
      .eq("recipient", recipient)
      .eq("purpose", purpose)
      .is("consumed_at", null)
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();

    if (fetchError || !otpRecord) {
      return jsonResponse({ error: "لا يوجد رمز تحقق نشط. يرجى طلب رمز جديد." }, 400);
    }

    if (new Date(otpRecord.expires_at).getTime() < Date.now()) {
      return jsonResponse({ error: "انتهت صلاحية رمز التحقق." }, 400);
    }

    if (otpRecord.attempts >= otpRecord.max_attempts) {
      return jsonResponse(
        { error: "تم استنفاد عدد المحاولات المسموح بها (3 محاولات). يرجى طلب رمز جديد." },
        429,
      );
    }

    const candidateHash = await hashOtp(recipient, purpose, code);
    const isMatch = timingSafeEqual(candidateHash, otpRecord.code_hash);

    if (!isMatch) {
      const nextAttempts = otpRecord.attempts + 1;
      await supabaseAdmin
        .from("otp_verifications")
        .update({ attempts: nextAttempts })
        .eq("id", otpRecord.id);

      return jsonResponse(
        {
          error: "رمز التحقق غير صحيح.",
          remaining_attempts: Math.max(0, otpRecord.max_attempts - nextAttempts),
        },
        400,
      );
    }

    // Mark OTP as consumed
    const { error: consumeError } = await supabaseAdmin
      .from("otp_verifications")
      .update({ consumed_at: new Date().toISOString() })
      .eq("id", otpRecord.id);

    if (consumeError) {
      return jsonResponse({ error: "Failed to finalize OTP verification" }, 500);
    }

    // Confirm user's email in Supabase Auth immediately after SIGNUP OTP verification
    let emailConfirmed = false;
    if (purpose === "SIGNUP") {
      let targetUserId: string | null = otpRecord.user_id ?? null;

      if (!targetUserId) {
        const { data: usersPage } = await supabaseAdmin.auth.admin.listUsers({
          page: 1,
          perPage: 1000,
        });
        const matched = usersPage?.users?.find(
          (u) => u.email?.trim().toLowerCase() === recipient,
        );
        targetUserId = matched?.id ?? null;
      }

      if (targetUserId) {
        const { error: confirmError } =
          await supabaseAdmin.auth.admin.updateUserById(targetUserId, {
            email_confirm: true,
          });
        if (confirmError) {
          return jsonResponse(
            {
              error: "تم التحقق من الرمز لكن تعذّر تفعيل الحساب تلقائياً.",
              detail: confirmError.message,
            },
            500,
          );
        }
        emailConfirmed = true;
      }
    }

    return jsonResponse({ ok: true, verified: true, email_confirmed: emailConfirmed });
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    return jsonResponse({ error: "Verification error", detail: message }, 500);
  }
});
