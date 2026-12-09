# fetch_realtime.py  |  geen extra packages nodig, enkel .env met NMBS_KEY
# Haalt elk uur de realtime trip-updates op en bewaart ze als JSON in data/realtime/.
import http.client, json, logging, os, sys, time, urllib.request
from datetime import datetime
from pathlib import Path

## logt naar logs/fetch_realtime.log, en ook naar de console als die er is (niet bij pythonw)
LOG_DIR = Path(__file__).resolve().parent / "logs"
LOG_DIR.mkdir(exist_ok=True)
handlers = [logging.FileHandler(LOG_DIR / "fetch_realtime.log", encoding="utf-8")]
if sys.stdout:
    handlers.append(logging.StreamHandler(sys.stdout))
logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s", handlers=handlers)

## lees api key in voor de gegevens van de nmbs
URL = "https://api-management-opendata-production.azure-api.net/api/gtfs/feed/nmbssncb/rt/trip-update/?format=json"
INTERVAL_SEC = 300
OUT_DIR = Path(__file__).resolve().parent / "data" / "realtime"
OUT_DIR.mkdir(parents=True, exist_ok=True)

# .env inlezen zonder extra package
for line in (Path(__file__).resolve().parent / ".env").read_text(encoding="utf-8").splitlines():
    if "=" in line and not line.strip().startswith("#"):
        k, v = line.split("=", 1)
        os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))
KEY = os.environ["NMBS_KEY"]

last_ts = None
logging.info("Start. Elke %s seconden ophalen.", INTERVAL_SEC)
while True:
    try:
        ## vraagt de gegevens op van de api
        req = urllib.request.Request(URL, headers={"Ocp-Apim-Subscription-Key": KEY})
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
        ## lees antwoord als json
        data = json.loads(raw.decode("utf-8"))
        ts = data["header"]["timestamp"]
        ## if (tijdstip van momentopname = de vorige)
        if ts == last_ts:
            ## dan is er niks aan slaat hij die over
            logging.info("zelfde snapshot, overgeslagen")
        else:
            ## anders slaat hij het bestand op met rt_.....
            name = datetime.now().strftime("rt_%Y%m%d_%H%M%S.json")
            ## voor uitval .tmp
            tmp = OUT_DIR / (name + ".tmp")
            tmp.write_bytes(raw)
            tmp.replace(OUT_DIR / name)
            last_ts = ts
            logging.info("opgeslagen %s %s bytes", name, len(raw))
    ## OSError = netwerkfouten (ook geen internet na opstarten), HTTPException = verbroken antwoord
    except (OSError, http.client.HTTPException, ValueError, KeyError) as e:
        logging.warning("fout: %s", e)
    ## wacht 300 seconden (5 minuten)
    time.sleep(INTERVAL_SEC)