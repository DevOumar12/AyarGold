-- ============================================================================
-- Ayar Gold (عيار الذهب) — Full Cloud Backup Tables & Constraints
-- Fixes:
-- 1. Allows 'SOLD' transaction type and 'REPAY_*' / 'INVESTOR_GOLD' payment methods
-- 2. Adds investors, investor_entries, and customer_settlements tables with RLS
-- ============================================================================

-- 1. Expand CHECK constraints on transactions and payment_splits to match all local app states
ALTER TABLE public.transactions
  DROP CONSTRAINT IF EXISTS transactions_type_check;
ALTER TABLE public.transactions
  ADD CONSTRAINT transactions_type_check
  CHECK (type IN ('BUY', 'SELL', 'SOLD'));

ALTER TABLE public.payment_splits
  DROP CONSTRAINT IF EXISTS payment_splits_method_check;
ALTER TABLE public.payment_splits
  ADD CONSTRAINT payment_splits_method_check
  CHECK (method IN (
    'CASH', 'BANKILY', 'MASRVI', 'SEDAD', 'CLICK', 'DEBT',
    'REPAY_CASH', 'REPAY_BANKILY', 'REPAY_MASRVI', 'REPAY_SEDAD', 'REPAY_CLICK',
    'INVESTOR_GOLD'
  ));

-- 2. Create investors table
CREATE TABLE IF NOT EXISTS public.investors (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id  UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  full_name    TEXT NOT NULL,
  phone        TEXT,
  balance_mru  NUMERIC(20, 4) NOT NULL DEFAULT 0,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_investors_merchant_id ON public.investors (merchant_id);

DROP TRIGGER IF EXISTS trg_investors_updated_at ON public.investors;
CREATE TRIGGER trg_investors_updated_at
  BEFORE UPDATE ON public.investors
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- 3. Create investor_entries table
CREATE TABLE IF NOT EXISTS public.investor_entries (
  id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id        UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  investor_id        UUID NOT NULL REFERENCES public.investors(id) ON DELETE CASCADE,
  type               TEXT NOT NULL CHECK (type IN ('RECEIVED', 'PAID_CASH', 'PAID_GOLD')),
  amount_mru         NUMERIC(20, 4) NOT NULL CHECK (amount_mru > 0),
  payment_method     TEXT NOT NULL,
  gold_weight_grams  NUMERIC(14, 4) CHECK (gold_weight_grams IS NULL OR gold_weight_grams > 0),
  gold_karat         NUMERIC(8, 4) CHECK (gold_karat IS NULL OR (gold_karat > 0 AND gold_karat <= 24)),
  note               TEXT,
  created_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_investor_entries_merchant_id ON public.investor_entries (merchant_id);
CREATE INDEX IF NOT EXISTS idx_investor_entries_investor_id ON public.investor_entries (investor_id);

-- 4. Create customer_settlements table
CREATE TABLE IF NOT EXISTS public.customer_settlements (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id     UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  customer_id     UUID NOT NULL REFERENCES public.customers(id) ON DELETE CASCADE,
  kind            TEXT NOT NULL CHECK (kind IN ('PAY_TO_CUSTOMER', 'ADD_SHOP_DEBT', 'RECEIVE_FROM_CUSTOMER', 'ADD_CLIENT_DEBT')),
  amount_mru      NUMERIC(20, 4) NOT NULL CHECK (amount_mru > 0),
  payment_method  TEXT NOT NULL,
  receipt_url     TEXT,
  note            TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_customer_settlements_merchant_id ON public.customer_settlements (merchant_id);
CREATE INDEX IF NOT EXISTS idx_customer_settlements_customer_id ON public.customer_settlements (customer_id);

-- 5. Grants & Row-Level Security
GRANT SELECT, INSERT, UPDATE, DELETE ON public.investors TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.investor_entries TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.customer_settlements TO authenticated;

ALTER TABLE public.investors            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.investor_entries     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_settlements ENABLE ROW LEVEL SECURITY;

-- investors policies
DROP POLICY IF EXISTS "investors_select_own" ON public.investors;
CREATE POLICY "investors_select_own"
  ON public.investors FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "investors_insert_own" ON public.investors;
CREATE POLICY "investors_insert_own"
  ON public.investors FOR INSERT TO authenticated
  WITH CHECK ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "investors_update_own" ON public.investors;
CREATE POLICY "investors_update_own"
  ON public.investors FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id)
  WITH CHECK ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "investors_delete_own" ON public.investors;
CREATE POLICY "investors_delete_own"
  ON public.investors FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);

-- investor_entries policies
DROP POLICY IF EXISTS "investor_entries_select_own" ON public.investor_entries;
CREATE POLICY "investor_entries_select_own"
  ON public.investor_entries FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "investor_entries_insert_own" ON public.investor_entries;
CREATE POLICY "investor_entries_insert_own"
  ON public.investor_entries FOR INSERT TO authenticated
  WITH CHECK (
    (SELECT auth.uid()) = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.investors i
      WHERE i.id = investor_id AND i.merchant_id = (SELECT auth.uid())
    )
  );

DROP POLICY IF EXISTS "investor_entries_update_own" ON public.investor_entries;
CREATE POLICY "investor_entries_update_own"
  ON public.investor_entries FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id)
  WITH CHECK (
    (SELECT auth.uid()) = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.investors i
      WHERE i.id = investor_id AND i.merchant_id = (SELECT auth.uid())
    )
  );

DROP POLICY IF EXISTS "investor_entries_delete_own" ON public.investor_entries;
CREATE POLICY "investor_entries_delete_own"
  ON public.investor_entries FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);

-- customer_settlements policies
DROP POLICY IF EXISTS "customer_settlements_select_own" ON public.customer_settlements;
CREATE POLICY "customer_settlements_select_own"
  ON public.customer_settlements FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "customer_settlements_insert_own" ON public.customer_settlements;
CREATE POLICY "customer_settlements_insert_own"
  ON public.customer_settlements FOR INSERT TO authenticated
  WITH CHECK (
    (SELECT auth.uid()) = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = customer_id AND c.merchant_id = (SELECT auth.uid())
    )
  );

DROP POLICY IF EXISTS "customer_settlements_update_own" ON public.customer_settlements;
CREATE POLICY "customer_settlements_update_own"
  ON public.customer_settlements FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id)
  WITH CHECK (
    (SELECT auth.uid()) = merchant_id
    AND EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = customer_id AND c.merchant_id = (SELECT auth.uid())
    )
  );

DROP POLICY IF EXISTS "customer_settlements_delete_own" ON public.customer_settlements;
CREATE POLICY "customer_settlements_delete_own"
  ON public.customer_settlements FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);
