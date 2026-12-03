-- ============================================================================
-- Ayar Gold (عيار الذهب) — Scheduled Market Rates Refresh & OTP Cleanup
-- FR-IN-01: Fetch GoldAPI.io & ExchangeRate-API every 5 minutes via pg_cron.
--
-- Prerequisites in Supabase Dashboard (Production):
--   1. Enable extensions: pg_cron, pg_net, vault
--   2. Add two secrets in Supabase Vault:
--        SELECT vault.create_secret('https://<PROJECT_REF>.supabase.co', 'project_url');
--        SELECT vault.create_secret('<CRON_SHARED_SECRET>', 'cron_secret');
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pg_cron;
CREATE EXTENSION IF NOT EXISTS pg_net;

-- 1. Cleanup expired OTP records every hour
SELECT cron.schedule(
  'cleanup-expired-otps',
  '0 * * * *',
  $$
    DELETE FROM public.otp_verifications
    WHERE expires_at < now() - interval '1 hour';
  $$
);

-- 2. Trigger fetch-market-rates Edge Function every 5 minutes (FR-IN-01)
-- Safe no-op if Vault secrets are not yet configured in local development.
CREATE OR REPLACE FUNCTION public.invoke_fetch_market_rates()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_project_url TEXT;
  v_cron_secret TEXT;
BEGIN
  SELECT decrypted_secret INTO v_project_url
  FROM vault.decrypted_secrets
  WHERE name = 'project_url'
  LIMIT 1;

  SELECT decrypted_secret INTO v_cron_secret
  FROM vault.decrypted_secrets
  WHERE name = 'cron_secret'
  LIMIT 1;

  IF v_project_url IS NULL OR v_cron_secret IS NULL THEN
    RAISE NOTICE 'Skipping fetch-market-rates cron: vault secrets project_url/cron_secret not configured.';
    RETURN;
  END IF;

  PERFORM net.http_post(
    url := v_project_url || '/functions/v1/fetch-market-rates',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', v_cron_secret
    ),
    body := '{}'::jsonb
  );
END;
$$;

SELECT cron.schedule(
  'fetch-market-rates-every-5m',
  '*/5 * * * *',
  $$SELECT public.invoke_fetch_market_rates();$$
);
