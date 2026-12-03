-- ============================================================================
-- Ayar Gold (عيار الذهب) — Initial PostgreSQL Schema
-- Matches SRS v1.0 (Section 7.3) & local Drift SQLite schema (lib/data/database.dart)
-- All financial and weight columns use NUMERIC to guarantee zero floating-point errors.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. Helper Trigger Function: automatically update updated_at timestamp
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. merchants (بيانات التجار وإعدادات المحل)
-- ----------------------------------------------------------------------------
CREATE TABLE public.merchants (
  id                  UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  shop_name           TEXT NOT NULL DEFAULT '',
  owner_name          TEXT NOT NULL DEFAULT '',
  phone               TEXT,
  currency_type       TEXT NOT NULL DEFAULT 'MRU'
                      CHECK (currency_type IN ('MRU', 'MRO')),
  pricing_source      TEXT NOT NULL DEFAULT 'API'
                      CHECK (pricing_source IN ('API', 'MANUAL')),
  manual_base_22k     NUMERIC(18, 4)
                      CHECK (manual_base_22k IS NULL OR manual_base_22k > 0),
  manual_usd_to_mru   NUMERIC(18, 4)
                      CHECK (manual_usd_to_mru IS NULL OR manual_usd_to_mru > 0),
  batch_target_grams  NUMERIC(14, 4) NOT NULL DEFAULT 500
                      CHECK (batch_target_grams > 0),
  is_dark_mode        BOOLEAN NOT NULL DEFAULT TRUE,
  biometric_enabled   BOOLEAN NOT NULL DEFAULT FALSE,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_merchants_updated_at
  BEFORE UPDATE ON public.merchants
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- Automatically provision a merchant profile whenever a new user signs up
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.merchants (id, shop_name, owner_name, phone)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'shop_name', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'owner_name', ''),
    COALESCE(NEW.phone, NEW.raw_user_meta_data ->> 'phone')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- ----------------------------------------------------------------------------
-- 3. batches (دفعات تجميع السبائك)
-- ----------------------------------------------------------------------------
CREATE TABLE public.batches (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id         UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  batch_name          TEXT NOT NULL,
  target_weight       NUMERIC(14, 4) NOT NULL CHECK (target_weight > 0),
  current_weight      NUMERIC(14, 4) NOT NULL DEFAULT 0 CHECK (current_weight >= 0),
  weighted_karat      NUMERIC(8, 4)  NOT NULL DEFAULT 0
                      CHECK (weighted_karat >= 0 AND weighted_karat <= 24),
  total_cost_mru      NUMERIC(20, 4) NOT NULL DEFAULT 0 CHECK (total_cost_mru >= 0),
  sale_price_mru      NUMERIC(20, 4) CHECK (sale_price_mru IS NULL OR sale_price_mru > 0),
  net_profit_mru      NUMERIC(20, 4),
  status              TEXT NOT NULL DEFAULT 'OPEN'
                      CHECK (status IN ('OPEN', 'CLOSED')),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_batches_merchant_id ON public.batches (merchant_id);
CREATE INDEX idx_batches_merchant_status ON public.batches (merchant_id, status);
CREATE INDEX idx_batches_created_at ON public.batches (created_at DESC);

CREATE TRIGGER trg_batches_updated_at
  BEFORE UPDATE ON public.batches
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 4. customers (دفتر العملاء والموردين)
-- ----------------------------------------------------------------------------
CREATE TABLE public.customers (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id         UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  full_name           TEXT NOT NULL,
  phone               TEXT,
  balance_mru         NUMERIC(20, 4) NOT NULL DEFAULT 0,
  balance_gold_24k    NUMERIC(14, 4) NOT NULL DEFAULT 0,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_customers_merchant_id ON public.customers (merchant_id);
CREATE INDEX idx_customers_merchant_name ON public.customers (merchant_id, full_name);

CREATE TRIGGER trg_customers_updated_at
  BEFORE UPDATE ON public.customers
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 5. transactions (المشتريات والمبيعات)
-- ----------------------------------------------------------------------------
CREATE TABLE public.transactions (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id         UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  batch_id            UUID NOT NULL REFERENCES public.batches(id) ON DELETE RESTRICT,
  customer_id         UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  type                TEXT NOT NULL CHECK (type IN ('BUY', 'SELL')),
  weight_grams        NUMERIC(14, 4) NOT NULL CHECK (weight_grams > 0),
  measured_karat      NUMERIC(8, 4)  NOT NULL
                      CHECK (measured_karat > 0 AND measured_karat <= 24),
  base_22k_price      NUMERIC(18, 4) NOT NULL CHECK (base_22k_price > 0),
  total_amount_mru    NUMERIC(20, 4) NOT NULL CHECK (total_amount_mru > 0),
  sync_status         TEXT NOT NULL DEFAULT 'SYNCED'
                      CHECK (sync_status IN ('PENDING', 'SYNCED', 'FAILED')),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_transactions_merchant_id ON public.transactions (merchant_id);
CREATE INDEX idx_transactions_batch_id ON public.transactions (batch_id);
CREATE INDEX idx_transactions_customer_id ON public.transactions (customer_id);
CREATE INDEX idx_transactions_created_at ON public.transactions (created_at DESC);

-- Automatically recalculate batch aggregates (current_weight, weighted_karat, total_cost_mru)
-- Formula FR-DM-02: weighted_karat = SUM(weight * karat) / SUM(weight)
CREATE OR REPLACE FUNCTION public.recalculate_batch_stats()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_batch_id UUID;
  v_weight   NUMERIC(14, 4);
  v_karat    NUMERIC(8, 4);
  v_cost     NUMERIC(20, 4);
BEGIN
  v_batch_id := COALESCE(NEW.batch_id, OLD.batch_id);

  SELECT
    COALESCE(SUM(weight_grams), 0),
    CASE
      WHEN COALESCE(SUM(weight_grams), 0) > 0
        THEN ROUND(SUM(weight_grams * measured_karat) / SUM(weight_grams), 4)
      ELSE 0
    END,
    COALESCE(SUM(total_amount_mru), 0)
  INTO v_weight, v_karat, v_cost
  FROM public.transactions
  WHERE batch_id = v_batch_id
    AND type = 'BUY';

  UPDATE public.batches
  SET
    current_weight = v_weight,
    weighted_karat = v_karat,
    total_cost_mru = v_cost,
    net_profit_mru = CASE
      WHEN sale_price_mru IS NOT NULL THEN sale_price_mru - v_cost
      ELSE net_profit_mru
    END,
    updated_at = now()
  WHERE id = v_batch_id;

  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER trg_transactions_recalc_batch
  AFTER INSERT OR UPDATE OR DELETE ON public.transactions
  FOR EACH ROW
  EXECUTE FUNCTION public.recalculate_batch_stats();

-- ----------------------------------------------------------------------------
-- 6. payment_splits (تفاصيل الدفع المختلط)
-- ----------------------------------------------------------------------------
CREATE TABLE public.payment_splits (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id         UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  transaction_id      UUID NOT NULL REFERENCES public.transactions(id) ON DELETE CASCADE,
  method              TEXT NOT NULL
                      CHECK (method IN ('CASH', 'BANKILY', 'MASRVI', 'SEDAD', 'CLICK', 'DEBT')),
  amount_mru          NUMERIC(20, 4) NOT NULL CHECK (amount_mru > 0),
  receipt_url         TEXT,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_payment_splits_merchant_id ON public.payment_splits (merchant_id);
CREATE INDEX idx_payment_splits_transaction_id ON public.payment_splits (transaction_id);

-- ----------------------------------------------------------------------------
-- 7. market_rates (أسعار الذهب العالمية وسعر الصرف المحدثة كل 5 دقائق)
-- 1 troy ounce = 31.1034768 grams
-- 22K gram price in MRU = (xau_usd / 31.1034768) * (22 / 24) * usd_to_mru
-- ----------------------------------------------------------------------------
CREATE TABLE public.market_rates (
  id                  BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  xau_usd             NUMERIC(14, 4) NOT NULL CHECK (xau_usd > 0),
  usd_to_mru          NUMERIC(14, 4) NOT NULL CHECK (usd_to_mru > 0),
  base_22k_mru        NUMERIC(18, 4) GENERATED ALWAYS AS (
                        ROUND(((xau_usd / 31.1034768) * (22.0 / 24.0)) * usd_to_mru, 4)
                      ) STORED,
  source              TEXT NOT NULL DEFAULT 'API',
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_market_rates_updated_at ON public.market_rates (updated_at DESC);

-- ----------------------------------------------------------------------------
-- 8. otp_verifications (رموز التحقق OTP عبر Brevo — صلاحية 3 دقائق، 3 محاولات كحد أقصى)
-- Accessed strictly via Edge Functions using service_role.
-- ----------------------------------------------------------------------------
CREATE TABLE public.otp_verifications (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  recipient           TEXT NOT NULL,
  channel             TEXT NOT NULL CHECK (channel IN ('EMAIL', 'SMS')),
  purpose             TEXT NOT NULL CHECK (purpose IN ('SIGNUP', 'RESET_PASSWORD', 'LOGIN')),
  code_hash           TEXT NOT NULL,
  attempts            INT NOT NULL DEFAULT 0 CHECK (attempts >= 0 AND attempts <= 3),
  max_attempts        INT NOT NULL DEFAULT 3,
  expires_at          TIMESTAMPTZ NOT NULL,
  consumed_at         TIMESTAMPTZ,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_otp_recipient_purpose ON public.otp_verifications (recipient, purpose, created_at DESC);
CREATE INDEX idx_otp_expires_at ON public.otp_verifications (expires_at);


-- ============================================================================
-- Ayar Gold (عيار الذهب) — Row-Level Security (RLS) & Storage Policies
-- Enforces strict tenant isolation: auth.uid() = merchant_id (SRS Section 4.2)
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE public.merchants         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.batches           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_splits    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.market_rates      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.otp_verifications ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 1. merchants policies
-- ----------------------------------------------------------------------------
CREATE POLICY "merchants_select_own"
  ON public.merchants FOR SELECT
  TO authenticated
  USING (auth.uid() = id);

CREATE POLICY "merchants_insert_own"
  ON public.merchants FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = id);

CREATE POLICY "merchants_update_own"
  ON public.merchants FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- ----------------------------------------------------------------------------
-- 2. batches policies
-- ----------------------------------------------------------------------------
CREATE POLICY "batches_select_own"
  ON public.batches FOR SELECT
  TO authenticated
  USING (auth.uid() = merchant_id);

CREATE POLICY "batches_insert_own"
  ON public.batches FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = merchant_id);

CREATE POLICY "batches_update_own"
  ON public.batches FOR UPDATE
  TO authenticated
  USING (auth.uid() = merchant_id)
  WITH CHECK (auth.uid() = merchant_id);

CREATE POLICY "batches_delete_own"
  ON public.batches FOR DELETE
  TO authenticated
  USING (auth.uid() = merchant_id);

-- ----------------------------------------------------------------------------
-- 3. customers policies
-- ----------------------------------------------------------------------------
CREATE POLICY "customers_select_own"
  ON public.customers FOR SELECT
  TO authenticated
  USING (auth.uid() = merchant_id);

CREATE POLICY "customers_insert_own"
  ON public.customers FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = merchant_id);

CREATE POLICY "customers_update_own"
  ON public.customers FOR UPDATE
  TO authenticated
  USING (auth.uid() = merchant_id)
  WITH CHECK (auth.uid() = merchant_id);

CREATE POLICY "customers_delete_own"
  ON public.customers FOR DELETE
  TO authenticated
  USING (auth.uid() = merchant_id);

-- ----------------------------------------------------------------------------
-- 4. transactions policies (with cross-table ownership verification)
-- ----------------------------------------------------------------------------
CREATE POLICY "transactions_select_own"
  ON public.transactions FOR SELECT
  TO authenticated
  USING (auth.uid() = merchant_id);

CREATE POLICY "transactions_insert_own"
  ON public.transactions FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.batches b
      WHERE b.id = batch_id AND b.merchant_id = auth.uid()
    )
    AND (
      customer_id IS NULL OR EXISTS (
        SELECT 1 FROM public.customers c
        WHERE c.id = customer_id AND c.merchant_id = auth.uid()
      )
    )
  );

CREATE POLICY "transactions_update_own"
  ON public.transactions FOR UPDATE
  TO authenticated
  USING (auth.uid() = merchant_id)
  WITH CHECK (
    auth.uid() = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.batches b
      WHERE b.id = batch_id AND b.merchant_id = auth.uid()
    )
    AND (
      customer_id IS NULL OR EXISTS (
        SELECT 1 FROM public.customers c
        WHERE c.id = customer_id AND c.merchant_id = auth.uid()
      )
    )
  );

CREATE POLICY "transactions_delete_own"
  ON public.transactions FOR DELETE
  TO authenticated
  USING (auth.uid() = merchant_id);

-- ----------------------------------------------------------------------------
-- 5. payment_splits policies (with parent transaction ownership verification)
-- ----------------------------------------------------------------------------
CREATE POLICY "payment_splits_select_own"
  ON public.payment_splits FOR SELECT
  TO authenticated
  USING (auth.uid() = merchant_id);

CREATE POLICY "payment_splits_insert_own"
  ON public.payment_splits FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.transactions t
      WHERE t.id = transaction_id AND t.merchant_id = auth.uid()
    )
  );

CREATE POLICY "payment_splits_update_own"
  ON public.payment_splits FOR UPDATE
  TO authenticated
  USING (auth.uid() = merchant_id)
  WITH CHECK (
    auth.uid() = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.transactions t
      WHERE t.id = transaction_id AND t.merchant_id = auth.uid()
    )
  );

CREATE POLICY "payment_splits_delete_own"
  ON public.payment_splits FOR DELETE
  TO authenticated
  USING (auth.uid() = merchant_id);

-- ----------------------------------------------------------------------------
-- 6. market_rates policies (read-only for authenticated merchants; writes via service_role)
-- ----------------------------------------------------------------------------
CREATE POLICY "market_rates_select_authenticated"
  ON public.market_rates FOR SELECT
  TO authenticated
  USING (TRUE);

-- ----------------------------------------------------------------------------
-- 7. otp_verifications: intentionally NO policies for anon/authenticated.
--    Only Edge Functions using service_role can read/write OTP records.
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- 8. Storage Bucket: receipts (صور إيصالات بنكيلي، مصرفي، سداد، كليك)
--    Private bucket; each merchant can only access objects under <auth.uid()>/...
-- ----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'receipts',
  'receipts',
  FALSE,
  5242880, -- 5 MB max per receipt image
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "receipts_select_own_folder"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'receipts'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "receipts_insert_own_folder"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'receipts'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "receipts_update_own_folder"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'receipts'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "receipts_delete_own_folder"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'receipts'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );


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
