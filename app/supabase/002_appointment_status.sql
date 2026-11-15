-- Gardening Evolution: κατάσταση ραντεβού (Επισκέφθηκα / Αναβλήθηκε / Ακυρώθηκε)
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.

alter table public.appointments
  add column if not exists status text not null default 'scheduled'
  check (status in ('scheduled', 'visited', 'postponed', 'cancelled'));
