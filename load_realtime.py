# load_realtime.py  |  pip install mysql-connector-python
# Laadt alle JSON-snapshots uit data/realtime/ in nmbs_staging.realtime_stop_updates.
# Herhaalbaar: INSERT IGNORE slaat reeds geladen rijen over.
import json, glob, gzip, os
from pathlib import Path
import mysql.connector

BASE = Path(__file__).resolve().parent
for line in (BASE / ".env").read_text(encoding="utf-8").splitlines():
    if "=" in line and not line.strip().startswith("#"):
        k, v = line.split("=", 1)
        os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))

DIR = BASE / "data" / "realtime"
conn = mysql.connector.connect(host=os.getenv("DB_HOST", "localhost"),
                               user=os.getenv("DB_USER", "root"),
                               password=os.environ["DB_PASSWORD"],
                               database="nmbs_staging")
cur = conn.cursor()

SQL = """INSERT IGNORE INTO realtime_stop_updates
(feed_timestamp,bestandsnaam,entity_id,trip_id,start_date,start_time,trip_relationship,trip_timestamp,
 stop_sequence,stop_id,stop_relationship,arrival_time,arrival_delay,departure_time,departure_delay)
VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)"""

# .json.gz = snapshots opgehaald door de GitHub Actions-workflow
for path in sorted(glob.glob(str(DIR / "*.json")) + glob.glob(str(DIR / "*.json.gz"))):
    with (gzip.open if path.endswith(".gz") else open)(path, "rt", encoding="utf-8") as f:
        data = json.load(f)
    ts = data["header"]["timestamp"]
    name = os.path.basename(path)
    rows = []
    for e in data.get("entity", []):
        tu = e.get("tripUpdate")
        if not tu:
            continue
        t = tu["trip"]
        tts = (tu.get("timestamp") or {}).get("low")
        for s in tu.get("stopTimeUpdate", []):
            if "stopSequence" not in s:  # feed laat dit soms weg; is deel van de primary key
                continue
            a, d = s.get("arrival") or {}, s.get("departure") or {}
            rows.append((ts, name, e.get("id"), t["tripId"], t["startDate"], t.get("startTime"),
                         t.get("scheduleRelationship"), tts, s["stopSequence"], s["stopId"],
                         s.get("scheduleRelationship"), a.get("time"), a.get("delay"),
                         d.get("time"), d.get("delay")))
    cur.executemany(SQL, rows)
    conn.commit()
    print(name, len(rows))

cur.close()
conn.close()