-- Gardening Evolution: εργαλεία και δέντρα/φυτά ανά σπίτι
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.
-- Χρειάζεται να έχει τρέξει πρώτα το 001_new_tables.sql.

-- Εργαλεία που έχει ή χρειάζεται ένα σπίτι
create table if not exists public.client_tools (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  tool_id uuid not null references public.tools(id) on delete cascade,
  quantity text,
  status text not null default 'owned' check (status in ('owned', 'needed')),
  notes text,
  created_at timestamptz default now()
);

-- Δέντρα & φυτά που έχει ένα σπίτι
create table if not exists public.client_plants (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  plant_id uuid not null references public.plants(id) on delete cascade,
  quantity text,                                -- π.χ. "3", "φράχτης 20 μ."
  notes text,                                   -- π.χ. "πίσω αυλή"
  created_at timestamptz default now()
);

-- Μόνο για συνδεδεμένους χρήστες
do $$
declare t text;
begin
  foreach t in array array['client_tools','client_plants'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "only logged in" on public.%I', t);
    execute format('create policy "only logged in" on public.%I
      for all to authenticated using (true) with check (true)', t);
  end loop;
end $$;
