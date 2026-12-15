-- Gardening Evolution: χάρτης κήπου για κάθε πελάτη
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.
-- Είναι ασφαλές να ξανατρέξει (idempotent).
--
-- Τι κάνει:
--  1. garden_maps: ένας χάρτης ανά πελάτη. Το οικόπεδο χωρίζεται σε
--     τετραγωνάκια (στήλες × σειρές, π.χ. 1 μ. το καθένα). Η στήλη «cells»
--     κρατά τι είναι κάθε τετραγωνάκι, ένα γράμμα για το καθένα:
--       . χώμα / τίποτα   h σπίτι   c μπετό   p διάδρομος
--       b παρτέρι         g γκαζόν  w πισίνα  r δρόμος
--       x εκτός οικοπέδου (για ακανόνιστο σχήμα κτήματος)
--  2. garden_map_plants: τα φυτά πάνω στον χάρτη, με τη θέση τους (x, y)
--     και πόσα τετραγωνάκια πιάνουν (w × h).
--  3. garden_plant_tasks: οι εργασίες κάθε φυτού του χάρτη: τι έγινε
--     (done = true, με ημερομηνία) και τι πρέπει να γίνει.
--  4. RLS «μόνο συνδεδεμένοι χρήστες» και καμία πρόσβαση στο anon,
--     όπως σε όλους τους άλλους πίνακες (006_security_hardening.sql).
-- Χρειάζεται να έχουν τρέξει πρώτα τα 001 και 004.

create table if not exists public.garden_maps (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null unique references public.clients(id) on delete cascade,
  cols int not null check (cols between 1 and 200),
  rows int not null check (rows between 1 and 200),
  cell_size_m numeric not null default 1 check (cell_size_m > 0),
  cells text not null default '',
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists public.garden_map_plants (
  id uuid primary key default gen_random_uuid(),
  map_id uuid not null references public.garden_maps(id) on delete cascade,
  plant_id uuid references public.plants(id) on delete set null,
  label text,                                   -- π.χ. «Λεμονιά δίπλα στην πόρτα»
  x int not null check (x >= 0),
  y int not null check (y >= 0),
  w int not null default 1 check (w between 1 and 50),
  h int not null default 1 check (h between 1 and 50),
  notes text,
  created_at timestamptz default now()
);
create index if not exists garden_map_plants_map_id_idx on public.garden_map_plants (map_id);

create table if not exists public.garden_plant_tasks (
  id uuid primary key default gen_random_uuid(),
  map_plant_id uuid not null references public.garden_map_plants(id) on delete cascade,
  text text not null,                           -- π.χ. «Κλάδεμα», «Ψεκασμός για κοχύλι»
  done boolean not null default false,
  done_on date,                                 -- πότε έγινε
  due_on date,                                  -- πότε πρέπει να γίνει (προαιρετικό)
  created_at timestamptz default now()
);
create index if not exists garden_plant_tasks_map_plant_id_idx on public.garden_plant_tasks (map_plant_id);

do $$
declare t text;
begin
  foreach t in array array['garden_maps', 'garden_map_plants', 'garden_plant_tasks'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "only logged in" on public.%I', t);
    execute format('create policy "only logged in" on public.%I
      for all to authenticated using (true) with check (true)', t);
    execute format('revoke all on public.%I from anon', t);
  end loop;
end $$;

-- Έλεγχος: τρεις γραμμές, όλες με rls_on = true.
select c.relname as table_name, c.relrowsecurity as rls_on
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in ('garden_maps', 'garden_map_plants', 'garden_plant_tasks');
