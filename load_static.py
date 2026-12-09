# load_static.py  |  pip install mysql-connector-python
# Laadt de GTFS-bestanden uit data/static/ in nmbs_staging.stg_* (alle kolommen als tekst).
# De tabellen worden telkens opnieuw aangemaakt vanuit de header van het bestand
# (statische planning heeft geen historiek). Daarna script_bi.sql opnieuw draaien.
import csv, os, sys
from pathlib import Path
import mysql.connector

BASE = Path(__file__).resolve().parent
for line in (BASE / ".env").read_text(encoding="utf-8").splitlines():
    if "=" in line and not line.strip().startswith("#"):
        k, v = line.split("=", 1)
        os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))

DIR = BASE / "data" / "static"
NAMES = ["agency", "calendar", "calendar_dates", "feed_info", "routes",
         "stops", "stop_times", "transfers", "translations", "trips"]
BATCH = 20000

conn = mysql.connector.connect(host=os.getenv("DB_HOST", "localhost"),
                               user=os.getenv("DB_USER", "root"),
                               password=os.environ["DB_PASSWORD"])
cur = conn.cursor()
cur.execute("CREATE DATABASE IF NOT EXISTS nmbs_staging CHARACTER SET utf8mb4")

for name in NAMES:
    path = next((p for p in (DIR / f"{name}.txt", DIR / f"{name}.csv") if p.exists()), None)
    if path is None:
        print(f"{name}: bestand ontbreekt in {DIR}", file=sys.stderr)
        continue
    with open(path, encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f)
        header = [h.strip() for h in next(reader)]
        cols = ", ".join(f"`{h}` VARCHAR(1000)" for h in header)
        table = f"nmbs_staging.stg_{name}"
        cur.execute(f"DROP TABLE IF EXISTS {table}")
        cur.execute(f"CREATE TABLE {table} ({cols}) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4")
        sql = (f"INSERT INTO {table} ({', '.join('`'+h+'`' for h in header)}) "
               f"VALUES ({', '.join(['%s'] * len(header))})")
        n, batch = 0, []
        for row in reader:
            if not row:
                continue
            row = (row + [None] * len(header))[:len(header)]
            batch.append(row)  # ruw laden: lege tekst blijft tekst, NULL volgt in silver
            if len(batch) >= BATCH:
                cur.executemany(sql, batch); conn.commit(); n += len(batch); batch = []
        if batch:
            cur.executemany(sql, batch); conn.commit(); n += len(batch)
    print(f"stg_{name}: {n} rijen")

cur.close()
conn.close()