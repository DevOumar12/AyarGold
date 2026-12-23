-- ============================================================================
-- Ayar Gold (عيار الذهب) — OAuth (Google / Apple) Profile Provisioning & MRO Default
-- ============================================================================

ALTER TABLE public.merchants
  ALTER COLUMN currency_type SET DEFAULT 'MRO';

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.merchants (id, shop_name, owner_name, phone, currency_type)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'shop_name', ''),
    COALESCE(
      NULLIF(NEW.raw_user_meta_data ->> 'owner_name', ''),
      NULLIF(NEW.raw_user_meta_data ->> 'full_name', ''),
      NULLIF(NEW.raw_user_meta_data ->> 'name', ''),
      ''
    ),
    COALESCE(NEW.phone, NEW.raw_user_meta_data ->> 'phone'),
    'MRO'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
