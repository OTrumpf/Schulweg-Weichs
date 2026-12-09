# Schulweg-Weichs

Open in a browser on a mobile phone, desktop or computer: https://otrumpf.github.io/Schulweg-Weichs/

## Einstellungen (Zahnrad)

- **Zur Schule:** Verbindungen ab N Minuten vor Schulbeginn (Vorgabe 110 min, also ab 6:05).
- **Nach Hause:** Verbindungen ab N Minuten vor Schulende (Vorgabe 15 min, also ab 12:30).
- **DB-Vergleich:** gleicht die S-Bahn-Abschnitte mit der DB-Schnittstelle „OpenBoards“ ab. DB-Zeiten erscheinen nur, wenn sie von den MVV-Daten abweichen.

Die Einstellungen werden im Browser (localStorage) gespeichert, nur auf dem jeweiligen Gerät.

## DB-Vergleich einrichten

Die Seite nutzt die DB-Schnittstelle **OpenBoards** (DB InfraGO, Nachfolger von „Timetables“, das Mitte 2027 abgeschaltet wird und keine neuen Abos mehr annimmt). OpenBoards liefert nur Bahnverkehr, abgeglichen werden daher nur die S-Bahn-Abschnitte; die Haltestellen werden über ihre DHID (z. B. `de:09174:6800`) aus der MVG-Antwort angefragt.

1. Im [DB API Marketplace](https://developers.deutschebahn.com/db-api-marketplace/apis/product/open-boards) anmelden, eine Anwendung anlegen und OpenBoards mit dem Plan **Free** abonnieren. Man erhält Client-ID und Client-Secret.
2. Variante A: Client-ID und Client-Secret direkt in den Einstellungen eintragen. Die DB erlaubt Browser-Anfragen (CORS); die Schlüssel liegen dann nur im localStorage des Geräts.
3. Variante B: `db-proxy/worker.js` als Cloudflare Worker anlegen, `DB_CLIENT_ID`, `DB_API_KEY` (Client-Secret) und `ALLOW_ORIGIN=https://otrumpf.github.io` als Secrets setzen und die Worker-Adresse in den Einstellungen unter „Proxy-Adresse“ eintragen. Dann bleiben die Schlüssel ganz aus dem Browser.

## Dev-Version

`index-dev.html` ist die Entwicklungsversion (https://otrumpf.github.io/Schulweg-Weichs/index-dev.html) mit Einstellungen in drei Tabs: **Schulweg** (bis zu 3 Start- und 3 Ziel-Haltestellen per MVV-Suche; bei mehreren wechselt ein Auswahlfeld in der Überschrift), **Zeiten** (Schulbeginn, Schulende, Vorlaufzeiten) und **DB-Vergleich**. Sie speichert unter einem eigenen Schlüssel (`schulweg-settings-dev`) und übernimmt beim ersten Start die Werte der normalen Seite. `index.html` bleibt unverändert.
