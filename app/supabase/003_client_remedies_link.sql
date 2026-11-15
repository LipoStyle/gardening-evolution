-- Gardening Evolution: φάρμακα σπιτιού ↔ κεντρικό αρχείο φαρμάκων
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.
-- Προσθέτει μόνο δύο στήλες. Το site συνεχίζει να δουλεύει όπως πριν
-- (διαβάζει το name και το status, που μένουν ως έχουν).

-- Σύνδεση με το φάρμακο του κεντρικού αρχείου
alter table public.client_remedies
  add column if not exists remedy_id uuid references public.remedies(id) on delete set null;

-- Πόση ποσότητα υπάρχει σε αυτό το σπίτι, π.χ. "2 lt"
alter table public.client_remedies
  add column if not exists quantity text;
