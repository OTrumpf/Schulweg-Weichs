# Schulweg-Weichs

Open in a browser on a mobile phone, desktop or computer: https://otrumpf.github.io/Schulweg-Weichs/

## Einstellungen (Zahnrad)

- **Zur Schule:** Verbindungen ab N Minuten vor Schulbeginn (Vorgabe 110 min, also ab 6:05).
- **Nach Hause:** Verbindungen ab N Minuten vor Schulende (Vorgabe 15 min, also ab 12:30).
- **DB-Vergleich:** gleicht die S-Bahn-Abschnitte mit der DB-Schnittstelle „Timetables“ ab. DB-Zeiten erscheinen nur, wenn sie von den MVV-Daten abweichen.

Die Einstellungen werden im Browser (localStorage) gespeichert, nur auf dem jeweiligen Gerät.

## DB-Vergleich einrichten

Eine kostenlose, schlüssellose DB-Schnittstelle, die direkt im Browser funktioniert, gibt es derzeit nicht (v6.db.transport.rest ist seit Mai 2026 nicht mehr nutzbar). Daher:

1. Kostenloses Konto im [DB API Marketplace](https://developers.deutschebahn.com/db-api-marketplace/apis/) anlegen, eine Anwendung erstellen und die API **Timetables** abonnieren. Man erhält Client-ID und API-Key.
2. Variante A: Client-ID und API-Key direkt in den Einstellungen eintragen. Funktioniert nur, wenn die DB-Schnittstelle Browser-Anfragen (CORS) erlaubt.
3. Variante B (empfohlen): `db-proxy/worker.js` als Cloudflare Worker anlegen, `DB_CLIENT_ID`, `DB_API_KEY` und `ALLOW_ORIGIN=https://otrumpf.github.io` als Secrets setzen und die Worker-Adresse in den Einstellungen unter „Proxy-Adresse“ eintragen.
