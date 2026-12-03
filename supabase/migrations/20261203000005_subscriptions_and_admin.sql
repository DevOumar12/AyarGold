-- ============================================================================
-- Ayar Gold (عيار الذهب) — SaaS Subscriptions & Admin Management
-- ============================================================================

-- 1. Add subscription & role columns to public.merchants
ALTER TABLE public.merchants
  ADD COLUMN IF NOT EXISTS role TEXT NOT NULL DEFAULT 'MERCHANT'
    CHECK (role IN ('MERCHANT', 'ADMIN')),
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS subscription_plan TEXT NOT NULL DEFAULT 'TRIAL'
    CHECK (subscription_plan IN ('TRIAL', 'MONTHLY', 'YEARLY')),
  ADD COLUMN IF NOT EXISTS subscription_ends_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '14 days');

CREATE INDEX IF NOT EXISTS idx_merchants_active_ends
  ON public.merchants (is_active, subscription_ends_at);

-- 2. Helper function to check if current user is ADMIN (SECURITY DEFINER avoids RLS recursion)
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.merchants
    WHERE id = auth.uid() AND role = 'ADMIN'
  );
$$;

-- 3. Trigger to prevent non-admin merchants from tampering with their own role or subscription
CREATE OR REPLACE FUNCTION public.prevent_merchant_self_escalation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Allow service_role / SQL Editor (auth.uid() IS NULL) and ADMIN users
  IF auth.uid() IS NULL OR public.is_admin() THEN
    RETURN NEW;
  END IF;

  IF NEW.role IS DISTINCT FROM OLD.role
     OR NEW.is_active IS DISTINCT FROM OLD.is_active
     OR NEW.subscription_plan IS DISTINCT FROM OLD.subscription_plan
     OR NEW.subscription_ends_at IS DISTINCT FROM OLD.subscription_ends_at THEN
    RAISE EXCEPTION 'Only administrators can modify role or subscription fields.';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_merchants_protect_subscription ON public.merchants;
CREATE TRIGGER trg_merchants_protect_subscription
  BEFORE UPDATE ON public.merchants
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_merchant_self_escalation();

-- 4. Admin RLS policies on public.merchants
DROP POLICY IF EXISTS "merchants_admin_select_all" ON public.merchants;
CREATE POLICY "merchants_admin_select_all"
  ON public.merchants FOR SELECT
  TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "merchants_admin_update_all" ON public.merchants;
CREATE POLICY "merchants_admin_update_all"
  ON public.merchants FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- 5. Promote owner account (oumarmoustapha400@gmail.com) to ADMIN if already registered
UPDATE public.merchants m
SET role = 'ADMIN', subscription_plan = 'YEARLY', subscription_ends_at = now() + interval '10 years'
FROM auth.users u
WHERE m.id = u.id AND lower(u.email) = 'oumarmoustapha400@gmail.com';
