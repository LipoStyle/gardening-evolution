-- Gardening Evolution: νέοι πίνακες για την εφαρμογή
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.
-- Δεν πειράζει κανέναν από τους υπάρχοντες πίνακες σου.

-- Αποθήκες (Βαν, Αποθήκη σπιτιού κ.λπ.)
create table if not exists public.storages (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  notes text,
  created_at timestamptz default now()
);

-- Εργαλεία
create table if not exists public.tools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  model text,                                   -- μάρκα / μοντέλο
  purchase_date date,
  status text not null default 'ok'
    check (status in ('ok', 'service', 'broken')),  -- λειτουργεί / σέρβις / χαλασμένο
  storage_id uuid references public.storages(id) on delete set null,
  notes text,
  created_at timestamptz default now()
);

-- Φάρμακα (κεντρικό αρχείο)
create table if not exists public.remedies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  active_ingredient text,                       -- δραστική ουσία
  kind text,                                    -- Μυκητοκτόνο, Εντομοκτόνο, Λίπασμα...
  dosage text,
  quantity text,                                -- π.χ. "2 lt"
  expiry_date date,
  storage_id uuid references public.storages(id) on delete set null,
  notes text,
  created_at timestamptz default now()
);

-- Δέντρα & Φυτά (οδηγός φροντίδας)
create table if not exists public.plants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  scientific_name text,
  kind text,                                    -- Δέντρο, Θάμνος, Αρωματικό...
  prune_months int[] not null default '{}',     -- μήνες κλαδέματος 1-12
  pruning text,                                 -- πώς κλαδεύεται
  watering text,
  fertilizing text,
  diseases text,
  sun_soil text,
  notes text,
  created_at timestamptz default now()
);

-- Ραντεβού (τι έχει προγραμματιστεί στο ημερολόγιο)
create table if not exists public.appointments (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  starts_at timestamptz not null,
  job text,                                     -- π.χ. "Κλάδεμα"
  notes text,
  created_at timestamptz default now()
);
create index if not exists appointments_starts_at_idx on public.appointments (starts_at);

-- Ασφάλεια: οι νέοι πίνακες είναι προσβάσιμοι ΜΟΝΟ σε συνδεδεμένους χρήστες.
-- (Το site δεν τους χρησιμοποιεί, άρα δεν επηρεάζεται.)
do $$
declare t text;
begin
  foreach t in array array['storages','tools','remedies','plants','appointments'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "only logged in" on public.%I', t);
    execute format('create policy "only logged in" on public.%I
      for all to authenticated using (true) with check (true)', t);
  end loop;
end $$;
