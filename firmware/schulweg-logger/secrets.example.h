// Vorlage: nach secrets.h kopieren und ausfüllen. secrets.h steht in
// .gitignore und landet nicht im Repository.
// Alle Werte können alternativ als Build-Flags gesetzt werden, z.B.
//   PLATFORMIO_BUILD_FLAGS='-DWIFI_SSID=\"MeinWLAN\" -DWIFI_PASS=\"geheim\"'
#pragma once

#ifndef WIFI_SSID
#define WIFI_SSID  "MeinWLAN"
#endif
#ifndef WIFI_PASS
#define WIFI_PASS  "geheim"
#endif

// Optional: zweites WLAN (leer lassen, wenn nicht benötigt)
#ifndef WIFI_SSID2
#define WIFI_SSID2 ""
#endif
#ifndef WIFI_PASS2
#define WIFI_PASS2 ""
#endif

// Zugang für das Firmware-Update im Browser: http://schulweg.local/update
#ifndef OTA_USER
#define OTA_USER   "admin"
#endif
#ifndef OTA_PASS
#define OTA_PASS   "schulweg"
#endif
