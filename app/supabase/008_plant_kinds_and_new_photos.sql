-- Gardening Evolution: νέες κατηγορίες φυτών + φωτογραφίες για τα νέα φυτά
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.
-- Είναι ασφαλές να ξανατρέξει. Χρειάζεται πρώτα το 007_plant_photos.sql.
--
-- 1. Βάζει σε κάθε φυτό τη σωστή κατηγορία από τη νέα λίστα
--    (η παλιά «Πόα» χωρίστηκε σε Πολυετές ανθοφόρο / Αγρωστώδες / Εδαφοκάλυψη κ.λπ.).
-- 2. Βάζει φωτογραφία από το Wikimedia Commons (ελεύθερη άδεια) στα φυτά
--    που προστέθηκαν μετά το 007, μόνο αν δεν έχουν ήδη.

-- 1. Κατηγορίες
update public.plants p
set kind = v.kind
from (values
  ('Ελιά', 'Οπωροφόρο'),
  ('Λεμονιά', 'Οπωροφόρο'),
  ('Μανταρινιά', 'Οπωροφόρο'),
  ('Πορτοκαλιά', 'Οπωροφόρο'),
  ('Ροδιά (κανονική)', 'Οπωροφόρο'),
  ('Βερικοκιά', 'Οπωροφόρο'),
  ('Μουσμουλιά', 'Οπωροφόρο'),
  ('Μουριά', 'Δέντρο'),
  ('Δάφνη', 'Δέντρο'),
  ('Θούγια', 'Κωνοφόρο'),
  ('Κυπαρίσσι', 'Κωνοφόρο'),
  ('Φοίνικας Κανάριων Νήσων', 'Φοίνικας & κύκας'),
  ('Κύκας', 'Φοίνικας & κύκας'),
  ('Βιβούρνο', 'Θάμνος'),
  ('Γαρδένια', 'Θάμνος'),
  ('Ευώνυμο ποικιλόχρωμο', 'Θάμνος'),
  ('Ιβίσκος', 'Θάμνος'),
  ('Καλλιστήμονας', 'Θάμνος'),
  ('Καρίσσα', 'Θάμνος'),
  ('Λαντάνα', 'Θάμνος'),
  ('Λευκόφυλλο', 'Θάμνος'),
  ('Ορτανσία', 'Θάμνος'),
  ('Πικροδάφνη', 'Θάμνος'),
  ('Τεύκριο', 'Θάμνος'),
  ('Φωτίνια', 'Θάμνος'),
  ('Νυχτολούλουδο', 'Θάμνος'),
  ('Σολάνο', 'Θάμνος'),
  ('Βουκαμβίλια', 'Αναρριχώμενο'),
  ('Γιασεμί', 'Αναρριχώμενο'),
  ('Ρυγχόσπερμο', 'Αναρριχώμενο'),
  ('Αστέρι', 'Πολυετές ανθοφόρο'),
  ('Γαρύφαλλο', 'Πολυετές ανθοφόρο'),
  ('Χρυσάνθεμο', 'Πολυετές ανθοφόρο'),
  ('Σάλβια μικρόφυλλη', 'Πολυετές ανθοφόρο'),
  ('Σάλβια μπλε-μωβ', 'Πολυετές ανθοφόρο'),
  ('Κόκκινο πεννισέτο', 'Αγρωστώδες'),
  ('Πράσινο πεννισέτο', 'Αγρωστώδες'),
  ('Στίπα', 'Αγρωστώδες'),
  ('Δεντρολίβανο', 'Αρωματικό'),
  ('Λεβάντα', 'Αρωματικό'),
  ('Αγκάθι του Χριστού', 'Παχύφυτο & κάκτος'),
  ('Καλαγχόη', 'Παχύφυτο & κάκτος'),
  ('Κάλλα', 'Βολβώδες'),
  ('Βίνκα', 'Εδαφοκάλυψη')
) as v(name, kind)
where p.name = v.name;

-- 2. Φωτογραφίες
update public.plants p
set photo_url = v.url,
    photo_credit = v.credit
from (values
  ('Αγκάθι του Χριστού', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/77/Euphorbia_Milii_flowers.jpg/960px-Euphorbia_Milii_flowers.jpg', 'Ezra Katz · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Βερικοκιά', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/05/Apricot_fruits_on_tree%2C_Ni%C4%9Fde_2017-08-05_01-1.jpg/960px-Apricot_fruits_on_tree%2C_Ni%C4%9Fde_2017-08-05_01-1.jpg', 'Zeynel Cebeci · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Βίνκα', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/03/Vinca_major_-_Flower_and_bud.jpg/960px-Vinca_major_-_Flower_and_bud.jpg', 'Didier Descouens · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Δάφνη', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1c/Laurus-nobilis-Sitia-Crete.jpg/960px-Laurus-nobilis-Sitia-Crete.jpg', 'Petro Stelte · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Καλαγχόη', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fc/Vivipary_in_Kalanchoe_daigremontiana.jpg/960px-Vivipary_in_Kalanchoe_daigremontiana.jpg', 'Gmihail at Serbian Wikipedia · CC BY-SA 3.0 rs · Wikimedia Commons'),
  ('Κάλλα', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a2/Zantedeschia_aethiopica_-1.jpg/960px-Zantedeschia_aethiopica_-1.jpg', 'Eric Hunt · CC BY-SA 2.5 · Wikimedia Commons'),
  ('Κυπαρίσσι', 'https://upload.wikimedia.org/wikipedia/commons/3/32/Cupressus_sempervirens_Stricta.jpg', 'Public domain · Wikimedia Commons'),
  ('Μουσμουλιά', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/17/Loquat-0.jpg/960px-Loquat-0.jpg', 'Aftabbanoori · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Νυχτολούλουδο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/02/Cestrum_nocturnum_%282464189820%29.jpg/960px-Cestrum_nocturnum_%282464189820%29.jpg', 'Dinesh Valke · CC BY-SA 2.0 · Wikimedia Commons'),
  ('Ρυγχόσπερμο', 'https://upload.wikimedia.org/wikipedia/commons/9/92/Trachelospermum_jasminoides1215878198.jpg', 'Scott Zona · CC BY 2.0 · Wikimedia Commons'),
  ('Σάλβια μικρόφυλλη', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fe/Salvia_microphylla1.jpg/960px-Salvia_microphylla1.jpg', 'KENPEI · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Σάλβια μπλε-μωβ', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d6/%28MHNT%29_Salvia_guaranitica_purple_bloom_-_Les_Martels%2C_Giroussens_Tarn.jpg/960px-%28MHNT%29_Salvia_guaranitica_purple_bloom_-_Les_Martels%2C_Giroussens_Tarn.jpg', 'Didier Descouens · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Σολάνο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6f/Lycianthes_rantonnetii00.jpg/960px-Lycianthes_rantonnetii00.jpg', 'Paul venter · CC BY-SA 3.0 · Wikimedia Commons')
) as v(name, url, credit)
where p.name = v.name
  and p.photo_url is null;

-- Έλεγχος
select kind, count(*) as fyta, count(*) filter (where photo_url is null) as xoris_fotografia
from public.plants
group by kind
order by kind;
