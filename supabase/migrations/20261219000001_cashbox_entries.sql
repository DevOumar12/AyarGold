-- ============================================================================
-- Ayar Gold (عيار الذهب) — Cashbox (الصندوق ورأس المال والمصاريف)
-- Tracks capital deposits/withdrawals, gold purchase deductions, ingot sale
-- inflows, debt repayments, and shop expenses.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.cashbox_entries (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  merchant_id      UUID NOT NULL REFERENCES public.merchants(id) ON DELETE CASCADE,
  type             TEXT NOT NULL CHECK (type IN (
                     'CAPITAL_IN',
                     'CAPITAL_OUT',
                     'GOLD_BUY',
                     'GOLD_SELL',
                     'EXPENSE',
                     'DEBT_REPAY_IN',
                     'DEBT_REPAY_OUT'
                   )),
  amount_mru       NUMERIC(20, 4) NOT NULL CHECK (amount_mru > 0),
  payment_method   TEXT NOT NULL DEFAULT 'CASH',
  category         TEXT,
  note             TEXT,
  reference_tx_id  UUID,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_cashbox_entries_merchant_created
  ON public.cashbox_entries (merchant_id, created_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.cashbox_entries TO authenticated;

ALTER TABLE public.cashbox_entries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "cashbox_entries_select_own" ON public.cashbox_entries;
CREATE POLICY "cashbox_entries_select_own"
  ON public.cashbox_entries FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "cashbox_entries_insert_own" ON public.cashbox_entries;
CREATE POLICY "cashbox_entries_insert_own"
  ON public.cashbox_entries FOR INSERT TO authenticated
  WITH CHECK ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "cashbox_entries_update_own" ON public.cashbox_entries;
CREATE POLICY "cashbox_entries_update_own"
  ON public.cashbox_entries FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id)
  WITH CHECK ((SELECT auth.uid()) = merchant_id);

DROP POLICY IF EXISTS "cashbox_entries_delete_own" ON public.cashbox_entries;
CREATE POLICY "cashbox_entries_delete_own"
  ON public.cashbox_entries FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = merchant_id);
