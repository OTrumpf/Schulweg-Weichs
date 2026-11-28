#!/bin/bash
# Startet die Schulweg-Seite lokal auf dem Mac unter http://localhost:8765
# (als file:// geöffnet blockiert der MVG-Server die Live-Abfrage).
cd "$(dirname "$0")" || exit 1
PORT=8765
if ! lsof -iTCP:$PORT -sTCP:LISTEN >/dev/null 2>&1; then
  /usr/bin/python3 -m http.server $PORT --bind 127.0.0.1 >/dev/null 2>&1 &
  sleep 1
fi
open -a Safari "http://localhost:$PORT/index.html"
echo "Schulweg-Seite läuft unter http://localhost:$PORT/index.html"
echo "Dieses Fenster kann offen bleiben. Zum Beenden: Ctrl+C oder Terminal schließen."
wait
