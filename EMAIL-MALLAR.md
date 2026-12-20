# Mejlmallar på tre språk

Mejlet med inloggningskoden kommer på det språk som personen har valt i Kenova. Det första mejlet går på språket som valts på inloggningssidan.

Klistra in mallarna nedan i Supabase → **Authentication → Emails → Templates**. Gör det i **båda** mallarna **Magic link** och **Confirm signup**. Både ämnesraden (Subject) och innehållet (Body) ska bytas ut.

## Subject

```
{{ if eq (printf "%v" .Data.lang) "pl" }}Twój kod logowania do Kenova: {{ .Token }}{{ else if eq (printf "%v" .Data.lang) "en" }}Your Kenova login code: {{ .Token }}{{ else }}Din inloggningskod till Kenova: {{ .Token }}{{ end }}
```

## Body (Message body / Source)

```html
{{ if eq (printf "%v" .Data.lang) "pl" }}
<h2>Zaloguj się do Kenova</h2>
<p>Twój kod logowania:</p>
<p style="font-size:28px;font-weight:bold;letter-spacing:4px">{{ .Token }}</p>
<p>Wpisz kod w aplikacji lub kliknij link: <a href="{{ .ConfirmationURL }}">Zaloguj się</a></p>
<p style="color:#666;font-size:13px">Jeśli to nie Ty próbowałeś się zalogować, zignoruj tę wiadomość.</p>
{{ else if eq (printf "%v" .Data.lang) "en" }}
<h2>Log in to Kenova</h2>
<p>Your login code:</p>
<p style="font-size:28px;font-weight:bold;letter-spacing:4px">{{ .Token }}</p>
<p>Enter the code in the app, or click the link: <a href="{{ .ConfirmationURL }}">Log in</a></p>
<p style="color:#666;font-size:13px">If you did not try to log in, you can ignore this email.</p>
{{ else }}
<h2>Logga in på Kenova</h2>
<p>Din inloggningskod:</p>
<p style="font-size:28px;font-weight:bold;letter-spacing:4px">{{ .Token }}</p>
<p>Skriv in koden i appen, eller klicka på länken: <a href="{{ .ConfirmationURL }}">Logga in</a></p>
<p style="color:#666;font-size:13px">Om det inte var du som försökte logga in kan du strunta i det här mejlet.</p>
{{ end }}
```

Tryck **Save changes** efter varje mall.
