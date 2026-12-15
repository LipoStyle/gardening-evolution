-- Gardening Evolution: θωράκιση ασφάλειας της βάσης (RLS σε ΟΛΟΥΣ τους πίνακες)
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.
-- Είναι ασφαλές να ξανατρέξει (idempotent).
--
-- Τι κάνει:
--  1. Ενεργοποιεί RLS σε κάθε πίνακα της εφαρμογής, με πολιτική
--     «μόνο συνδεδεμένοι χρήστες». Οι εγγραφές νέων χρηστών είναι κλειστές
--     στη Supabase, άρα «συνδεδεμένος» = μόνο εσύ.
--  2. Αφαιρεί κάθε δικαίωμα του ρόλου anon (μη συνδεδεμένοι) σε αυτούς τους
--     πίνακες, ώστε ακόμη κι αν κάποτε σβηστεί κατά λάθος το RLS,
--     να μη φαίνεται τίποτα χωρίς σύνδεση.
--  3. Προσθέτει ευρετήρια στα client_id για γρηγορότερες σελίδες πελάτη.
--
-- Μετά το Run, το site και η εφαρμογή δουλεύουν κανονικά αφού συνδεθείς.

do $$
declare t text;
begin
  foreach t in array array[
    'clients', 'client_jobs', 'client_payments', 'client_remedies',
    'client_visits', 'client_calendar_logs',
    'storages', 'tools', 'remedies', 'plants', 'appointments',
    'client_tools', 'client_plants', 'extra_jobs'
  ] loop
    if to_regclass('public.' || t) is null then
      raise notice 'Ο πίνακας % δεν υπάρχει, παραλείπεται', t;
      continue;
    end if;
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "only logged in" on public.%I', t);
    execute format('create policy "only logged in" on public.%I
      for all to authenticated using (true) with check (true)', t);
    execute format('revoke all on public.%I from anon', t);
  end loop;
end $$;

-- Ευρετήρια στα client_id (οι σελίδες πελάτη φιλτράρουν πάντα με αυτό)
do $$
declare t text;
begin
  foreach t in array array[
    'client_jobs', 'client_payments', 'client_remedies', 'client_visits',
    'client_calendar_logs', 'appointments', 'client_tools', 'client_plants'
  ] loop
    if exists (select 1 from information_schema.columns
               where table_schema = 'public' and table_name = t
                 and column_name = 'client_id') then
      execute format('create index if not exists %I on public.%I (client_id)',
                     t || '_client_id_idx', t);
    end if;
  end loop;
end $$;

-- Έλεγχος: κάθε γραμμή πρέπει να έχει rls_on = true.
-- Αν δεις κάποιον πίνακα με false, πες το μου.
select c.relname as table_name,
       c.relrowsecurity as rls_on,
       (select count(*) from pg_policies p
         where p.schemaname = 'public' and p.tablename = c.relname) as policies
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by rls_on, table_name;
