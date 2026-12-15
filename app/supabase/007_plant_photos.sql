-- Gardening Evolution: φωτογραφίες στα δέντρα & φυτά
-- Τρέξ' το μία φορά: Supabase → SQL Editor → New query → επικόλληση → Run.
-- Είναι ασφαλές να ξανατρέξει (idempotent).
--
-- Τι κάνει:
--  1. Προσθέτει στον πίνακα plants τις στήλες photo_url και photo_credit.
--  2. Φτιάχνει ΙΔΙΩΤΙΚΟ χώρο αρχείων (bucket) «plant-photos» για τις
--     φωτογραφίες που ανεβάζεις εσύ από το κινητό/υπολογιστή. Τις βλέπουν
--     και τις αλλάζουν μόνο συνδεδεμένοι χρήστες (δηλαδή μόνο εσύ).
--  3. Βάζει φωτογραφία στα φυτά που υπάρχουν ήδη, μόνο αν δεν έχουν ήδη.
--     Οι φωτογραφίες είναι από το Wikimedia Commons, με ελεύθερη άδεια
--     (Creative Commons ή δημόσιο κτήμα). Η άδεια ζητά να αναφέρεται
--     ο δημιουργός, γι' αυτό κρατάμε το photo_credit.

-- 1. Στήλες
alter table public.plants
  add column if not exists photo_url text,
  add column if not exists photo_credit text;

-- 2. Ιδιωτικός χώρος αρχείων (μέχρι 10 MB ανά φωτογραφία)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('plant-photos', 'plant-photos', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic', 'image/heif'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "plant photos: logged in read" on storage.objects;
drop policy if exists "plant photos: logged in insert" on storage.objects;
drop policy if exists "plant photos: logged in update" on storage.objects;
drop policy if exists "plant photos: logged in delete" on storage.objects;

create policy "plant photos: logged in read" on storage.objects
  for select to authenticated using (bucket_id = 'plant-photos');
create policy "plant photos: logged in insert" on storage.objects
  for insert to authenticated with check (bucket_id = 'plant-photos');
create policy "plant photos: logged in update" on storage.objects
  for update to authenticated using (bucket_id = 'plant-photos') with check (bucket_id = 'plant-photos');
create policy "plant photos: logged in delete" on storage.objects
  for delete to authenticated using (bucket_id = 'plant-photos');

-- 3. Φωτογραφίες για τα φυτά που υπάρχουν ήδη (ταίριασμα με το όνομα)
update public.plants p
set photo_url = v.url,
    photo_credit = v.credit
from (values
  ('Αστέρι', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/85/Symphyotrichum_novi-belgii_97930086.jpg/960px-Symphyotrichum_novi-belgii_97930086.jpg', 'maureen_c-m · CC BY 4.0 · Wikimedia Commons'),
  ('Βιβούρνο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e0/Laurustinus_%28Viburnum_tinus%29_fruits_%2815726383257%29.jpg/960px-Laurustinus_%28Viburnum_tinus%29_fruits_%2815726383257%29.jpg', 'Bernard DUPONT from FRANCE · CC BY-SA 2.0 · Wikimedia Commons'),
  ('Βουκαμβίλια', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b9/Bugenwilla.D%C5%82ugo_kwitnaca_roslina.jpg/960px-Bugenwilla.D%C5%82ugo_kwitnaca_roslina.jpg', 'Zbigniew Niepokój · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Γαρδένια', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/54/Gardenia_jasminoides_flower_Argentina.jpg/960px-Gardenia_jasminoides_flower_Argentina.jpg', 'Adriel anv00 · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Γαρύφαλλο', 'https://upload.wikimedia.org/wikipedia/commons/3/3b/W_carnation4051.jpg', '草花写真館 · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Γιασεμί', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cd/Jasmim-amarelo%2C_Jasminum_mesnyi%2C_em_Bag%C3%A9-RS%2C_Brasil_-_55412543649.jpg/960px-Jasmim-amarelo%2C_Jasminum_mesnyi%2C_em_Bag%C3%A9-RS%2C_Brasil_-_55412543649.jpg', 'O Tupinólogo · CC BY 4.0 · Wikimedia Commons'),
  ('Δεντρολίβανο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a3/Rosemary_in_bloom.JPG/960px-Rosemary_in_bloom.JPG', 'Margalob · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Ελιά', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d2/Koroneiki-Olive-Tree-Sitia-Crete-Greece-1.jpg/960px-Koroneiki-Olive-Tree-Sitia-Crete-Greece-1.jpg', 'Petro Stelte · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Ευώνυμο ποικιλόχρωμο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cd/Euonymus_japonicus_%27Aureo-marginatus%27_01.jpg/960px-Euonymus_japonicus_%27Aureo-marginatus%27_01.jpg', 'Digigalos · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Θούγια', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/bb/Platycladus_orientalis_Simatai.jpg/960px-Platycladus_orientalis_Simatai.jpg', 'yeowatzup at Flickr · CC BY 2.0 · Wikimedia Commons'),
  ('Ιβίσκος', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/21/Hibiscus_Brilliant.jpg/960px-Hibiscus_Brilliant.jpg', 'Andy / Andrew Fogg · CC BY 2.0 · Wikimedia Commons'),
  ('Καλλιστήμονας', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/90/Callistemon_citrinus-0878.jpg/960px-Callistemon_citrinus-0878.jpg', 'DirkHoffmann · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Καρίσσα', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/17/Starr_010820-0009_Carissa_macrocarpa.jpg/960px-Starr_010820-0009_Carissa_macrocarpa.jpg', 'Forest & Kim Starr · CC BY 3.0 · Wikimedia Commons'),
  ('Κόκκινο πεννισέτο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e9/Starr_040217-0077_Pennisetum_setaceum.jpg/960px-Starr_040217-0077_Pennisetum_setaceum.jpg', 'Forest & Kim Starr · CC BY 3.0 · Wikimedia Commons'),
  ('Κύκας', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/25/Cycas_revoluta_kz01.jpg/960px-Cycas_revoluta_kz01.jpg', 'Krzysztof Ziarnek, Kenraiz · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Λαντάνα', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/52/LantanaFlowerLeaves.jpg/960px-LantanaFlowerLeaves.jpg', 'Alvesgaspar · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Λεβάντα', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/34/Lavandula_angustifolia_%28English_lavender%29_%28SaatPilot%29.jpg/960px-Lavandula_angustifolia_%28English_lavender%29_%28SaatPilot%29.jpg', 'Steffen Bauer SaatPilot · CC BY 4.0 · Wikimedia Commons'),
  ('Λεμονιά', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/75/Citrus_x_Limon_JPG1a.jpg/960px-Citrus_x_Limon_JPG1a.jpg', 'Jean-Pol GRANDMONT · CC BY 3.0 · Wikimedia Commons'),
  ('Λευκόφυλλο', 'https://upload.wikimedia.org/wikipedia/commons/4/4d/Leucophyllum_frutescens_%28Purple_Sage%29_W2_IMG_1125.jpg', 'J.M.Garg · CC BY 3.0 · Wikimedia Commons'),
  ('Μανταρινιά', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/10/Citrus_reticulata_April_2013_Nordbaden.JPG/960px-Citrus_reticulata_April_2013_Nordbaden.JPG', '4028mdk09 · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Μουριά', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/47/Rosales_-_Morus_alba_-_3.jpg/960px-Rosales_-_Morus_alba_-_3.jpg', 'Emőke Dénes · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Ορτανσία', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/21/%28Natural%29_Hydrangea_macrophylla%2C_Iwafune%2C_Isumi%2C_Chiba%2C_Japan_2.jpg/960px-%28Natural%29_Hydrangea_macrophylla%2C_Iwafune%2C_Isumi%2C_Chiba%2C_Japan_2.jpg', 'belvedere04 · CC BY 4.0 · Wikimedia Commons'),
  ('Πικροδάφνη', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cc/Nerium_oleander_flowers_leaves.jpg/960px-Nerium_oleander_flowers_leaves.jpg', 'Alvesgaspar · CC BY 2.5 · Wikimedia Commons'),
  ('Πορτοκαλιά', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/22/Citrus_sinensis_-_Alipore_-_Kolkata_2013-02-10_4593.JPG/960px-Citrus_sinensis_-_Alipore_-_Kolkata_2013-02-10_4593.JPG', 'Biswarup Ganguly · CC BY 3.0 · Wikimedia Commons'),
  ('Πράσινο πεννισέτο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/39/Pennisetum_alopecuroides_-_Berlin_Botanical_Garden_-_IMG_8624.JPG/960px-Pennisetum_alopecuroides_-_Berlin_Botanical_Garden_-_IMG_8624.JPG', 'Daderot · Public domain · Wikimedia Commons'),
  ('Ροδιά (κανονική)', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/79/Punica_granatum_%28pomegranate%29%2C_pomegranate_shrub_with_an_orange-red_flower_and_rounding_fruits_%28SaatPilot%29.jpg/960px-Punica_granatum_%28pomegranate%29%2C_pomegranate_shrub_with_an_orange-red_flower_and_rounding_fruits_%28SaatPilot%29.jpg', 'Steffen Bauer SaatPilot · CC BY 4.0 · Wikimedia Commons'),
  ('Στίπα', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a7/Nassella_tenuissima.jpg/960px-Nassella_tenuissima.jpg', 'Stan Shebs · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Τεύκριο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/62/%28MHNT%29_Teucrium_fruticans_-_Flowers.jpg/960px-%28MHNT%29_Teucrium_fruticans_-_Flowers.jpg', 'Didier Descouens · CC BY-SA 4.0 · Wikimedia Commons'),
  ('Φοίνικας Κανάριων Νήσων', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/64/Phoenix_canariensis_%28Puntallana%29_01.jpg/960px-Phoenix_canariensis_%28Puntallana%29_01.jpg', 'Frank Vincentz · CC BY-SA 3.0 · Wikimedia Commons'),
  ('Φωτίνια', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8e/Photinia_fraseri_B.JPG/960px-Photinia_fraseri_B.JPG', 'Wouter Hagens · Public domain · Wikimedia Commons'),
  ('Χρυσάνθεμο', 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/84/Chrysanthemum.JPG/960px-Chrysanthemum.JPG', 'Aruna at Malayalam Wikipedia · CC BY-SA 3.0 · Wikimedia Commons')
) as v(name, url, credit)
where p.name = v.name
  and p.photo_url is null;

-- Έλεγχος: πόσα φυτά έχουν φωτογραφία
select count(*) filter (where photo_url is not null) as me_fotografia,
       count(*) as synolo
from public.plants;
