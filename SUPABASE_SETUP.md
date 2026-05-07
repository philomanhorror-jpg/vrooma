# Supabase Setup fuer Vrooma

## 1. Projekt erstellen

1. Gehe zu https://supabase.com/dashboard
2. Erstelle ein neues Projekt.
3. Oeffne im Projekt `Project Settings > API`.
4. Kopiere:
   - Project URL
   - anon/public key oder publishable key

## 2. Datenbank-Schema anlegen

1. Oeffne im Supabase Dashboard den SQL Editor.
2. Kopiere den Inhalt aus `supabase/schema.sql`.
3. Fuehre das SQL aus.

Das erstellt Tabellen fuer:

- `profiles`
- `posts`
- `post_media`
- `clubs`
- `club_members`
- Storage Bucket `post-media`

## 3. App mit Supabase starten

Die Keys werden nicht hart in den Code geschrieben. Starte Flutter so:

```sh
flutter run \
  --dart-define=SUPABASE_URL=https://dein-projekt.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=dein-public-key
```

Fuer den iPhone Simulator kannst du z.B.:

```sh
flutter run -d 04017650-B50E-4BDC-9E33-5135B53ADED7 \
  --dart-define=SUPABASE_URL=https://dein-projekt.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=dein-public-key
```

## 4. Aktueller Stand im Code

`supabase_flutter` ist installiert und die App initialisiert Supabase automatisch,
wenn beide Dart Defines gesetzt sind. Ohne diese Werte laeuft Vrooma weiter lokal
mit `shared_preferences`.

Der naechste Schritt ist die Migration der App-Logik:

1. AuthScreen auf Supabase Auth umstellen.
2. Feed aus `posts` + `post_media` laden.
3. Medien in Supabase Storage hochladen.
4. Clubs aus Supabase lesen/speichern.
5. Lokale `shared_preferences` nur noch als Cache oder gar nicht mehr nutzen.
