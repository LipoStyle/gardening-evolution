-- Gardening Evolution: «Έξτρα» δουλειές (πελάτες μιας φοράς, χωρίς συνδρομή)
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.

create table if not exists public.extra_jobs (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null,                  -- όνομα πελάτη
  mobile text,
  location text,                                -- περιοχή / διεύθυνση
  job text,                                     -- τι δουλειά θα γίνει
  notes text,
  price numeric,                                -- προαιρετικά: πόσο χρεώθηκε
  scheduled_at timestamptz not null,            -- μέρα και ώρα
  status text not null default 'scheduled'
    check (status in ('scheduled', 'done', 'cancelled')),
  created_at timestamptz default now()
);
create index if not exists extra_jobs_scheduled_at_idx on public.extra_jobs (scheduled_at);

-- Μόνο για συνδεδεμένους χρήστες
alter table public.extra_jobs enable row level security;
drop policy if exists "only logged in" on public.extra_jobs;
create policy "only logged in" on public.extra_jobs
  for all to authenticated using (true) with check (true);
