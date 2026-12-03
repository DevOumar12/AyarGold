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
