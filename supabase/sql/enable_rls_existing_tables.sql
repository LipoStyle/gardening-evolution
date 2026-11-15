-- Gardening Evolution: lock the original tables (RLS)
--
-- RUN THIS ONLY AFTER the Supabase Auth login is live on the website
-- (otherwise the site will stop seeing data until you log in through Supabase).
--
-- Supabase → SQL Editor → New query → paste → Run.
-- After this, only signed-in users (website and mobile app) can read or write.

do $$
declare t text;
begin
  foreach t in array array[
    'clients',
    'client_jobs',
    'client_payments',
    'client_remedies',
    'client_visits',
    'client_calendar_logs'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "only logged in" on public.%I', t);
    execute format('create policy "only logged in" on public.%I
      for all to authenticated using (true) with check (true)', t);
  end loop;
end $$;

-- Undo (if something goes wrong):
-- do $$
-- declare t text;
-- begin
--   foreach t in array array['clients','client_jobs','client_payments',
--     'client_remedies','client_visits','client_calendar_logs'] loop
--     execute format('alter table public.%I disable row level security', t);
--   end loop;
-- end $$;
