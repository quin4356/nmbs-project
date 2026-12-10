# NMBS/SNCB Punctualiteit & Netwerkanalyse

**Business Intelligence Project - Bachelor Toegepaste Informatica**  
Auteur: Quincy Cox  
Lector: Bruno Hermans  
Academiejaar: 2026-2027

## Overzicht

Dit project analyseert de punctualiteit en het netwerk van de NMBS/SNCB door:
- Statische GTFS-planning te combineren met realtime vertragingsdata
- Een Data Warehouse op te bouwen met een sterschema
- Een Power BI-dashboard te maken voor het management

## Projectstructuur

```
nmbs-project/
├── data/
│   ├── static/          # GTFS-bestanden (routes, stops, trips, etc.)
│   └── realtime/        # JSON-snapshots van realtime vertragingen
├── logs/                # Logbestanden
├── .env                 # Configuratie (API-key, database credentials)
├── fetch_realtime.py    # Haalt elke 5 min realtime data op
├── load_static.py       # Laadt GTFS in staging
├── load_realtime.py     # Laadt JSON-snapshots in staging
├── real_script_bi.sql   # Maakt realtime-tabellen aan
├── script_bi.sql        # Bronze/Silver/Archive transformatie
├── dwh_script.sql       # Bouwt het Data Warehouse
└── README.md            # Dit bestand
```

## Vereisten

| Component | Versie | Download |
|-----------|--------|----------|
| MySQL Server | 8.0+ | https://dev.mysql.com/downloads/mysql/ |
| Python | 3.12+ | https://www.python.org/downloads/ |
| mysql-connector-python | 9.0+ | `pip install mysql-connector-python` |
| Power BI Desktop | Nieuwste | https://powerbi.microsoft.com/ |
| MySQL Connector/NET | 8.0+ | https://dev.mysql.com/downloads/connector/net/ |

## Snelstart

### 1. Database opzetten

```bash
# Start MySQL Server
# Open MySQL Workbench en voer uit:
# 1. real_script_bi.sql  (maakt staging en bronze aan)
```

### 2. Configuratie

Maak een `.env` bestand aan in de hoofdmap:

```
NMBS_KEY=jouw-api-sleutel-hier
DB_HOST=localhost
DB_USER=root
DB_PASSWORD=jouw-mysql-wachtwoord
```

API-sleutel aanvragen: https://www.belgiantrain.be/en/3rd-party-services/mobility-service-providers/public-data

### 3. Statische data laden

```bash
# Plaats GTFS-bestanden in data/static/
python load_static.py

# Open MySQL Workbench en voer uit:
# 2. script_bi.sql  (bronze, silver, archive)
# 3. dwh_script.sql (data warehouse)
```

### 4. Realtime data verzamelen

```bash
# Start data collection (laat dit draaien)
python fetch_realtime.py

# Na voldoende snapshots (minimaal 1-2 uur):
python load_realtime.py

# Update warehouse in MySQL Workbench:
# 4. dwh_script.sql opnieuw uitvoeren
```

### 5. Power BI Dashboard

1. Installeer MySQL Connector/NET
2. Open Power BI Desktop
3. Get Data → MySQL database
4. Server: `localhost`, Database: `dwh`
5. Authenticatie: Database (gebruik DB_USER en DB_PASSWORD)
6. Selecteer alle dim_* en fact_* tabellen
7. Bouw visualisaties

## Architectuur

Het project gebruikt een **medallion architecture** met 5 lagen:

1. **Staging** (nmbs_staging): Ruwe data uit GTFS en JSON
2. **Bronze**: Ongewijzigde kopie met historiek
3. **Silver**: Opgeschoonde data met juiste datatypes
4. **Archive**: Afgekeurde rijen en logging
5. **Data Warehouse** (dwh): Sterschema voor rapportage

### Data Warehouse Schema

**Dimensies:**
- dim_date (730 rijen): Datums 2026-2027
- dim_time (1440 rijen): Minuten van de dag
- dim_stop (2891 rijen): Stations en perrons
- dim_route (1501 rijen): Treinroutes
- dim_trip (68154 rijen): Individuele ritten
- dim_punctuality (5 rijen): Punctualiteitsstatussen

**Feiten:**
- fact_stop_times (789239 rijen): Geplande haltes
- fact_delay: Waargenomen vertragingen per momentopname
- fact_transfer (725 rijen): Overstapmogelijkheden
- bridge_trip_date: Koppeling rit-datum

## Dashboard Vragen

Het dashboard beantwoordt o.a.:

**Punctualiteit:**
- Gemiddelde vertraging per dag/week/maand
- Percentage punctuele treinen (≤5 min vertraging)
- Routes en stations met meeste vertraging
- Verschil tussen piek- en daluren

**Netwerk:**
- Aantal treinen per dag/uur
- Drukste stations
- Stations met meeste directe verbindingen
- Gemiddelde reistijden
- Belangrijkste overstapknopen

**Realtime vs. Planning:**
- Verschil geplande vs. werkelijke aankomst
- Vertragingen per tijdstip
- Verband stationsgrootte en vertraging

## Onderhoud

### Nieuwe GTFS-feed laden

```bash
# 1. Plaats nieuwe bestanden in data/static/
python load_static.py

# 2. In MySQL Workbench:
#    - script_bi.sql
#    - dwh_script.sql

# 3. Ververs Power BI
```

### Realtime data bijwerken

```bash
# fetch_realtime.py draait continu
python load_realtime.py  # Laadt nieuwe snapshots

# Update warehouse in MySQL Workbench:
# dwh_script.sql

# Ververs Power BI
```

## Bekende Beperkingen

⚠️ **Belangrijk voor interpretatie:**

1. **63% ontbrekende realtime-gegevens**: Het punctualiteitspercentage geldt alleen voor haltes met data
2. **Beperkte tijdsperiode**: Data van slechts 3 dagen, niet representatief voor lange termijn trends
3. **14% niet-gematched ritten**: Sommige realtime ritten hebben geen geplande rit in GTFS
4. **Geen historiek statische planning**: Nieuwe GTFS-feed vervangt de oude volledig

Zie sectie 10.5 in het blueprint voor uitgebreide reflectie.

## Probleemoplossing

| Probleem | Oplossing |
|----------|-----------|
| 401-fout bij fetch_realtime.py | Controleer NMBS_KEY in .env |
| Access denied bij MySQL | Controleer DB_USER en DB_PASSWORD |
| Power BI kan niet verbinden | Installeer MySQL Connector/NET |
| Lege fact_delay | Voer eerst load_realtime.py en dwh_script.sql uit |

## Documentatie

- **Blueprint.md**: Volledig technisch en functioneel ontwerp
- **Installatiehandleiding**: Gedetailleerde stap-voor-stap instructies (zie sectie 8.6.2 in blueprint)
- **Code commentaar**: Inline uitleg in alle scripts

## Licentie & Contact

Dit is een schoolproject voor AP Hogeschool.  
Voor vragen: contacteer de lector Bruno Hermans.

---

**Laatste update**: 11 november 2026  
**Versie**: 1.0

## Automatisch elke 5 minuten (cron-job.org)
GitHub's eigen cron slaat runs vaak over. Daarom start cron-job.org de workflow elke 5 minuten.
1. GitHub → Settings → Developer settings → Fine-grained tokens → nieuw token, alleen voor `nmbs-project`, permissie **Actions: Read and write**.
2. cron-job.org → nieuwe cronjob:
   - URL: `https://api.github.com/repos/quin4356/nmbs-project/actions/workflows/fetch.yml/dispatches`
   - Schema: elke 5 minuten
   - Methode: `POST`, body: `{"ref":"main"}`
   - Headers: `Authorization: Bearer <token>`, `Accept: application/vnd.github+json`, `Content-Type: application/json`
3. Controleer in het tabblad **Actions** dat er elke 5 minuten een run komt.
