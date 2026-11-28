#!/usr/bin/env python3
"""Erzeugt ein fiktives Beispiel-Log im Format v1 (docs/log-format.md) zum Ausprobieren der App.

Linien, Zeiten und Umstiegshalte sind ERFUNDEN und dienen nur als Testdaten.
Aufruf: python3 scripts/beispieldaten.py > Beispieldaten/beispiel-log.jsonl
"""
import json, random, sys
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

TZ = ZoneInfo("Europe/Berlin")
random.seed(42)

# (Richtung, [(Linie, Typ, von, nach, Abfahrt hh:mm, Fahrzeit min, Fußweg vor diesem Leg)])
PATTERNS = [
    ("hin", [("S2", "SBAHN", "Dachau Bahnhof", "Röhrmoos", "06:52", 7, 0),
             ("704", "REGIONAL_BUS", "Röhrmoos", "Weichs, Realschule", "07:05", 14, 2)]),
    ("hin", [("S2", "SBAHN", "Dachau Bahnhof", "Röhrmoos", "07:12", 7, 0),
             ("704", "REGIONAL_BUS", "Röhrmoos", "Weichs, Realschule", "07:23", 14, 2)]),
    ("hin", [("703", "REGIONAL_BUS", "Dachau Bahnhof", "Weichs, Realschule", "07:05", 32, 0)]),
    ("rueck", [("704", "REGIONAL_BUS", "Weichs, Realschule", "Röhrmoos", "12:55", 14, 0),
               ("S2", "SBAHN", "Röhrmoos", "Dachau Bahnhof", "13:14", 7, 2)]),
    ("rueck", [("703", "REGIONAL_BUS", "Weichs, Realschule", "Dachau Bahnhof", "13:10", 32, 0)]),
    ("rueck", [("704", "REGIONAL_BUS", "Weichs, Realschule", "Röhrmoos", "13:25", 14, 0),
               ("S2", "SBAHN", "Röhrmoos", "Dachau Bahnhof", "13:34", 7, 2)]),
]
# Ersatz-Anschlüsse (nur einzelne Legs), damit verpasste Umstiege aufgelöst werden können
EXTRA = [
    ("hin", "704", "REGIONAL_BUS", "Röhrmoos", "Weichs, Realschule", "07:43", 14),
    ("rueck", "S2", "SBAHN", "Röhrmoos", "Dachau Bahnhof", "13:54", 7),
]

def ts(d):
    return int(d.timestamp())

def delay_for(typ, weekday):
    base = 1.6 if typ == "SBAHN" else 1.0
    if weekday == 0: base += 0.8      # montags etwas schlechter
    r = random.random()
    if r < 0.02: return None, True    # Ausfall
    d = max(-1, int(random.expovariate(1 / base)))
    if random.random() < 0.06: d += random.randint(5, 15)
    return d, False

out = []
day = datetime(2026, 10, 5, tzinfo=TZ)
while day < datetime(2026, 11, 28, tzinfo=TZ):
    if day.weekday() < 5 and not (datetime(2026, 11, 2, tzinfo=TZ) <= day <= datetime(2026, 11, 6, tzinfo=TZ)):
        out.append({"v": 1, "ts": ts(day.replace(hour=5, minute=58)), "ev": "boot"})
        legs_today = {}
        for dir_, legs in PATTERNS:
            vehicle = []
            for (line, typ, frm, to, hm, dur, walk) in legs:
                h, m = map(int, hm.split(":"))
                dp = day.replace(hour=h, minute=m)
                key = (line, frm, dp)
                if key not in legs_today:
                    dd, cx = delay_for(typ, day.weekday())
                    legs_today[key] = (dd, cx)
                vehicle.append((line, typ, frm, to, dp, dur, walk) + legs_today[key])
            cid = "|".join(f"{v[0]}@{ts(v[4])}" for v in vehicle)
            for i, (line, typ, frm, to, dp, dur, walk, dd, cx) in enumerate(vehicle):
                ap = dp + timedelta(minutes=dur)
                ad = None if dd is None else max(dd + random.choice([-1, 0, 0, 0, 1]), -1)
                # mehrere Messungen: Verspätung wächst bis zum Endwert
                steps = sorted({0, dd // 2 if dd and dd > 1 else 0, dd or 0})
                t0 = dp - timedelta(minutes=40)
                for k, s in enumerate(steps):
                    rec = {"v": 1, "ts": ts(t0 + timedelta(minutes=12 * k)), "dir": dir_, "cid": cid, "leg": i,
                           "legs": len(vehicle), "line": line, "type": typ, "from": frm, "to": to,
                           "dest": to, "dp": ts(dp), "dd": None if cx else s, "ap": ts(ap),
                           "ad": None if cx else (ad if k == len(steps) - 1 else s), "cx": 1 if cx else 0,
                           "walk": walk, "rt": 1, "pl": "1" if typ == "SBAHN" else None}
                    out.append(rec)
        for (dir_, line, typ, frm, to, hm, dur) in EXTRA:
            h, m = map(int, hm.split(":"))
            dp = day.replace(hour=h, minute=m)
            dd, cx = delay_for(typ, day.weekday())
            out.append({"v": 1, "ts": ts(dp - timedelta(minutes=5)), "dir": dir_, "cid": f"{line}@{ts(dp)}", "leg": 0,
                        "legs": 1, "line": line, "type": typ, "from": frm, "to": to, "dp": ts(dp), "dd": dd,
                        "ap": ts(dp + timedelta(minutes=dur)), "ad": dd, "cx": 1 if cx else 0, "walk": 0, "rt": 1})
    day += timedelta(days=1)

out.sort(key=lambda r: r["ts"])
for r in out:
    print(json.dumps({k: v for k, v in r.items() if v is not None}, ensure_ascii=False, separators=(",", ":")))
