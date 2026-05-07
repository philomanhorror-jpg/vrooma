# Vrooma Server

Eigener Auth-Server fuer Vrooma. Supabase wird dabei nur als Postgres/Storage-Backend genutzt; Login, Passwort-Hashing und Tokens laufen ueber diese API.

## Supabase vorbereiten

1. Supabase-Projekt erstellen.
2. In Supabase `SQL Editor` oeffnen.
3. Inhalt aus `server/schema.sql` ausfuehren.
4. Unter `Project Settings > API` diese Werte kopieren:
   - Project URL
   - `service_role` key

Der `service_role` key gehoert niemals in die Flutter-App. Er kommt nur als Environment Variable auf den Server.

## Lokal starten

```sh
cd server
SUPABASE_URL=https://dein-projekt.supabase.co \
SUPABASE_SERVICE_ROLE_KEY=dein-service-role-key \
JWT_SECRET=ein-langer-zufaelliger-geheimer-string \
npm start
```

Healthcheck:

```sh
curl http://localhost:8080/health
```

## API

`POST /auth/register`

```json
{
  "username": "phil",
  "email": "phil@example.com",
  "password": "mindestens8zeichen"
}
```

`POST /auth/login`

```json
{
  "email": "phil@example.com",
  "password": "mindestens8zeichen"
}
```

Beide Antworten enthalten:

```json
{
  "token": "jwt-token",
  "user": {
    "id": "...",
    "email": "phil@example.com",
    "username": "phil",
    "createdAt": "..."
  }
}
```

`GET /auth/me`

Header:

```txt
Authorization: Bearer jwt-token
```

`DELETE /auth/account`

Loescht den Account. Das ist wichtig fuer App Store Review, weil User ihren Account in der App entfernen koennen sollten.

## Feed und Clubs

Alle folgenden Endpunkte brauchen:

```txt
Authorization: Bearer jwt-token
```

`GET /posts`

Liefert den gemeinsamen Feed.

`POST /posts`

```json
{
  "brand": "Porsche",
  "model": "911",
  "location": "Berlin",
  "description": "Schöner Spot",
  "media": [
    {
      "type": "image",
      "mimeType": "image/jpeg",
      "dataBase64": "..."
    }
  ]
}
```

`DELETE /posts/:id`

Loescht eigene Posts inklusive Medien aus Storage.

`GET /clubs`

Liefert alle Clubs.

`POST /clubs`

```json
{
  "name": "Berlin Supercars",
  "description": "Spots aus Berlin",
  "brand": "Porsche",
  "model": "911"
}
```

`POST /clubs/:id/join`

`DELETE /clubs/:id/leave`

## Free Hosting

Render Free/Web Service ist fuer den Start ausreichend:

- Root directory: `server`
- Build command: leer lassen oder `npm install`
- Start command: `npm start`
- Environment Variables:
  - `SUPABASE_URL`
  - `SUPABASE_SERVICE_ROLE_KEY`
  - `JWT_SECRET`

Danach bekommt die Flutter-App eine API-URL wie:

```sh
flutter run --dart-define=API_BASE_URL=https://dein-server.onrender.com
```
