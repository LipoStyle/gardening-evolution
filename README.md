# Gardening Evolution

Εφαρμογή Flutter (web, Android, iOS) για τη διαχείριση της δουλειάς του κήπου, με Supabase για σύνδεση και δεδομένα.

- `app/` : ο κώδικας της εφαρμογής Flutter.
- `app/supabase/` και `supabase/sql/` : αρχεία SQL για τη βάση στη Supabase.
- `vercel.json` : το Vercel χτίζει την έκδοση web με `flutter build web`.

## Τοπική εκτέλεση

```bash
cd app
flutter pub get
flutter run -d chrome
```
