# Så lägger du upp Kennova

Det tar ungefär 30 minuter. Du behöver tre gratiskonton: Supabase (databas och inloggning), Netlify (själva webbsidan) och en e-posttjänst som skickar inloggningskoderna, till exempel Brevo eller Resend.

## 1. Skapa databasen i Supabase

1. Gå till supabase.com och skapa ett konto.
2. Klicka **New project**. Döp det till Kennova, välj ett lösenord (spara det) och välj regionen **Stockholm (eu-north-1)** om den finns, annars Frankfurt.
3. När projektet är klart: öppna **SQL Editor**, klicka **New query**, klistra in hela innehållet i filen `schema.sql` (ligger bredvid den här guiden) och klicka **Run**. Det ska stå "Success".

## 2. Ställ in inloggningen

1. Gå till **Authentication > Emails > Templates** (kan heta Email Templates).
2. Öppna mallen **Magic link** och lägg till den här raden i texten:
   `Din inloggningskod till Kennova: {{ .Token }}`
3. Gör samma sak i mallen **Confirm sign up**. Spara båda.
4. Gå till **Authentication > URL Configuration**. Den fylls i efter steg 4, när du har webbadressen.

## 3. Koppla en e-posttjänst (krävs för att anställda ska få koder)

Supabases inbyggda e-post skickar bara till dig själv och högst 2 mejl i timmen. För att anställda ska kunna logga in behövs en egen e-posttjänst:

1. Skapa ett gratiskonto hos till exempel **Brevo** eller **Resend** och följ deras steg för att verifiera din avsändaradress eller domän.
2. Hämta deras SMTP-uppgifter (server, port, användarnamn, lösenord).
3. I Supabase: **Authentication > Emails > SMTP Settings**, slå på **Enable custom SMTP** och fyll i uppgifterna. Avsändare: till exempel `noreply@dittforetag.se`, namn: Kennova.

Du kan hoppa över det här steget så länge bara du själv testar.

## 4. Lägg upp webbsidan på Netlify

1. Öppna `webapp/config.js` i en textredigerare (till exempel Anteckningar).
2. I Supabase: **Project Settings > API** (eller knappen **Connect**). Kopiera **Project URL** och nyckeln **anon / publishable** och klistra in dem i `config.js` i stället för `DIN-PROJEKT-ID` och `DIN-ANON-NYCKEL`. Spara.
   Använd aldrig nyckeln som heter **service_role** eller **secret**.
3. I Netlify: **Add new site > Import an existing project > GitHub** och välj repot `kennova`. Inställningarna läses från `netlify.toml`, så du klickar bara **Deploy**. (Utan GitHub: dra mappen `webapp` till app.netlify.com/drop.)
4. Du får en adress, till exempel `https://lysande-snickare-123.netlify.app`. Under **Site configuration > Change site name** kan du byta till exempel till `kennova-bygg`.
5. Tillbaka i Supabase, **Authentication > URL Configuration**: sätt **Site URL** till din Netlify-adress och lägg till samma adress under **Redirect URLs**.

## 5. Första inloggningen

1. Öppna din Netlify-adress, skriv din e-post och klicka **Skicka inloggningskod**.
2. Skriv in koden från mejlet. Första gången får du frågan **Kom igång**. Fyll i ditt namn och företagets namn. Du blir admin.
3. Gå till **Personal** och lägg till dina anställda med deras e-postadress och anställningsnumret från Fortnox.
4. Skicka länken till de anställda. De loggar in med sin e-post och en kod, och behöver inget lösenord.

På mobilen: öppna länken och välj **Lägg till på hemskärmen** (iPhone: dela-knappen, Android: menyn). Då fungerar Kennova som en app.

## Bra att veta

- Supabase gratisnivå pausar projekt som inte används på 7 dagar. Används appen varje vecka händer det inte, och ett pausat projekt kan startas igen från Supabase.
- Vill du uppdatera appen senare drar du bara den nya mappen till Netlify igen (**Deploys**, dra och släpp). Datan ligger kvar i Supabase.
- Behörigheterna styrs i databasen. En anställd kan bara läsa och ändra sina egna tidrader, och bara sina egna ÄTA som väntar på kund. Kunder, offerter och inställningar kan bara admin se.
