-- Grant explicit schema, table, and sequence privileges for PostgREST roles (Postgres 17)
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO service_role;
GRANT ALL ON ALL ROUTINES IN SCHEMA public TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON
  public.merchants,
  public.batches,
  public.customers,
  public.transactions,
  public.payment_splits
TO authenticated;

GRANT SELECT ON public.market_rates TO authenticated;

-- Configure Supabase Vault secrets in SQL Editor (replace placeholder with your CRON_SECRET):
-- SELECT vault.create_secret('https://<PROJECT_REF>.supabase.co', 'project_url');
-- SELECT vault.create_secret('<YOUR_CRON_SECRET>', 'cron_secret');
