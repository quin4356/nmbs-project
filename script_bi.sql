-- ============================================================
-- NMBS DWH: BRONZE + SILVER + ARCHIVE
-- Volgorde: 0 lagen -> 1 Bronze -> 2 Silver -> 3 Archive -> 4 Controles
-- Herhaalbaar: elk blok begint met DROP / DELETE
-- ============================================================

-- ============================================================
-- STAP 0: Lagen (databases)
-- BRONZE  = ruwe kopie van staging, ongewijzigd
-- SILVER  = opgeschoond + juiste datatypes
-- ARCHIVE = afgekeurde/aangepaste rijen en logging
-- ============================================================
CREATE DATABASE IF NOT EXISTS BRONZE;
CREATE DATABASE IF NOT EXISTS SILVER;
CREATE DATABASE IF NOT EXISTS ARCHIVE;

-- ============================================================
-- STAP 1: STAGING -> BRONZE
-- Patroon: DROP -> CREATE LIKE (zelfde kolommen) -> LoadTs toevoegen -> INSERT
-- ============================================================

-- Agency
DROP TABLE IF EXISTS BRONZE.Agency;
CREATE TABLE BRONZE.Agency LIKE nmbs_staging.stg_agency;
ALTER TABLE BRONZE.Agency ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.Agency SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_agency;

-- Calendar (wordt in Silver niet gebruikt, wel bewaard als ruwe bron)
DROP TABLE IF EXISTS BRONZE.Calendar;
CREATE TABLE BRONZE.Calendar LIKE nmbs_staging.stg_calendar;
ALTER TABLE BRONZE.Calendar ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.Calendar SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_calendar;

-- CalendarDates
DROP TABLE IF EXISTS BRONZE.CalendarDates;
CREATE TABLE BRONZE.CalendarDates LIKE nmbs_staging.stg_calendar_dates;
ALTER TABLE BRONZE.CalendarDates ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.CalendarDates SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_calendar_dates;

-- FeedInfo
DROP TABLE IF EXISTS BRONZE.FeedInfo;
CREATE TABLE BRONZE.FeedInfo LIKE nmbs_staging.stg_feed_info;
ALTER TABLE BRONZE.FeedInfo ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.FeedInfo SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_feed_info;

-- Routes
DROP TABLE IF EXISTS BRONZE.Routes;
CREATE TABLE BRONZE.Routes LIKE nmbs_staging.stg_routes;
ALTER TABLE BRONZE.Routes ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.Routes SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_routes;

-- Stops
DROP TABLE IF EXISTS BRONZE.Stops;
CREATE TABLE BRONZE.Stops LIKE nmbs_staging.stg_stops;
ALTER TABLE BRONZE.Stops ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.Stops SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_stops;

-- StopTimes (grootste tabel, kan even duren)
DROP TABLE IF EXISTS BRONZE.StopTimes;
CREATE TABLE BRONZE.StopTimes LIKE nmbs_staging.stg_stop_times;
ALTER TABLE BRONZE.StopTimes ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.StopTimes SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_stop_times;

-- Transfers
DROP TABLE IF EXISTS BRONZE.Transfers;
CREATE TABLE BRONZE.Transfers LIKE nmbs_staging.stg_transfers;
ALTER TABLE BRONZE.Transfers ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.Transfers SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_transfers;

-- Translations
DROP TABLE IF EXISTS BRONZE.Translations;
CREATE TABLE BRONZE.Translations LIKE nmbs_staging.stg_translations;
ALTER TABLE BRONZE.Translations ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.Translations SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_translations;

-- Trips
DROP TABLE IF EXISTS BRONZE.Trips;
CREATE TABLE BRONZE.Trips LIKE nmbs_staging.stg_trips;
ALTER TABLE BRONZE.Trips ADD COLUMN LoadTs DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
INSERT INTO BRONZE.Trips SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.stg_trips;

-- Controle 1: staging = Bronze
SELECT 'Agency' T, (SELECT COUNT(*) FROM nmbs_staging.stg_agency) S, (SELECT COUNT(*) FROM BRONZE.Agency) B
UNION ALL SELECT 'Calendar',      (SELECT COUNT(*) FROM nmbs_staging.stg_calendar),       (SELECT COUNT(*) FROM BRONZE.Calendar)
UNION ALL SELECT 'CalendarDates', (SELECT COUNT(*) FROM nmbs_staging.stg_calendar_dates), (SELECT COUNT(*) FROM BRONZE.CalendarDates)
UNION ALL SELECT 'FeedInfo',      (SELECT COUNT(*) FROM nmbs_staging.stg_feed_info),      (SELECT COUNT(*) FROM BRONZE.FeedInfo)
UNION ALL SELECT 'Routes',        (SELECT COUNT(*) FROM nmbs_staging.stg_routes),         (SELECT COUNT(*) FROM BRONZE.Routes)
UNION ALL SELECT 'Stops',         (SELECT COUNT(*) FROM nmbs_staging.stg_stops),          (SELECT COUNT(*) FROM BRONZE.Stops)
UNION ALL SELECT 'StopTimes',     (SELECT COUNT(*) FROM nmbs_staging.stg_stop_times),     (SELECT COUNT(*) FROM BRONZE.StopTimes)
UNION ALL SELECT 'Transfers',     (SELECT COUNT(*) FROM nmbs_staging.stg_transfers),      (SELECT COUNT(*) FROM BRONZE.Transfers)
UNION ALL SELECT 'Translations',  (SELECT COUNT(*) FROM nmbs_staging.stg_translations),   (SELECT COUNT(*) FROM BRONZE.Translations)
UNION ALL SELECT 'Trips',         (SELECT COUNT(*) FROM nmbs_staging.stg_trips),          (SELECT COUNT(*) FROM BRONZE.Trips);

-- ============================================================
-- STAP 2: BRONZE -> SILVER
-- Doel: juiste datatypes, PascalCase, opgeschoonde waarden
-- NULLIF(TRIM(x),'') = lege tekst wordt echt NULL
-- REPLACE(x,'\r','') = verwijdert Windows-regeleinde in laatste kolom
-- ============================================================

-- ---------- Agency ----------
DROP TABLE IF EXISTS SILVER.Agency;
CREATE TABLE SILVER.Agency (
    AgencyId       VARCHAR(20) PRIMARY KEY,
    AgencyName     VARCHAR(100),
    AgencyLang     CHAR(2),
    AgencyTimezone VARCHAR(50),
    AgencyUrl      VARCHAR(200)
);
INSERT INTO SILVER.Agency
SELECT TRIM(agency_id), TRIM(agency_name), TRIM(agency_lang),
       TRIM(agency_timezone), TRIM(agency_url)
FROM BRONZE.Agency;

-- ---------- FeedInfo ----------
-- Datums hebben een spatie ervoor (' 20261212'): TRIM, dan %Y%m%d -> DATE
DROP TABLE IF EXISTS SILVER.FeedInfo;
CREATE TABLE SILVER.FeedInfo (
    FeedId            VARCHAR(20) PRIMARY KEY,
    FeedPublisherName VARCHAR(100),
    FeedLang          CHAR(2),
    FeedStartDate     DATE,
    FeedEndDate       DATE,
    FeedVersion       VARCHAR(20)
);
INSERT INTO SILVER.FeedInfo
SELECT TRIM(feed_id), TRIM(feed_publisher_name), TRIM(feed_lang),
       STR_TO_DATE(TRIM(feed_start_date), '%Y%m%d'),
       STR_TO_DATE(TRIM(feed_end_date),   '%Y%m%d'),
       TRIM(feed_version)
FROM BRONZE.FeedInfo;

-- ---------- Routes ----------
-- 41 dubbele route_id (identieke kopieën): ROW_NUMBER, enkel rn = 1
-- Niet overgenomen: route_Description (enkel 'XXXX'), route_url, route_text_color (leeg/constant)
DROP TABLE IF EXISTS SILVER.Routes;
CREATE TABLE SILVER.Routes (
    RouteId        VARCHAR(30) PRIMARY KEY,
    AgencyId       VARCHAR(20),
    RouteShortName VARCHAR(10),
    RouteLongName  VARCHAR(100),
    RouteType      TINYINT,
    RouteColor     CHAR(6)
);
INSERT INTO SILVER.Routes
SELECT TRIM(route_id), TRIM(agency_id),
       NULLIF(TRIM(route_short_name), ''),
       NULLIF(TRIM(route_long_name), ''),
       CAST(TRIM(route_type) AS SIGNED),
       NULLIF(TRIM(route_color), '')
FROM (
    SELECT b.*, ROW_NUMBER() OVER (PARTITION BY route_id ORDER BY LoadTs) AS rn
    FROM BRONZE.Routes b
) x
WHERE rn = 1;

-- ---------- Stops ----------
-- 32 dubbele stop_id (identieke kopieën): ROW_NUMBER
-- stop_lat/lon hebben soms een decimale komma (51,0506): naar punt
DROP TABLE IF EXISTS SILVER.Stops;
CREATE TABLE SILVER.Stops (
    StopId        VARCHAR(40) PRIMARY KEY,
    StopName      VARCHAR(100),
    StopLat       DECIMAL(9,6),
    StopLon       DECIMAL(9,6),
    LocationType  TINYINT,          -- 0 = perron, 1 = station
    ParentStation VARCHAR(40),
    PlatformCode  VARCHAR(10)
);
INSERT INTO SILVER.Stops
SELECT TRIM(stop_id), TRIM(stop_name),
       CAST(REPLACE(TRIM(stop_lat), ',', '.') AS DECIMAL(9,6)),
       CAST(REPLACE(TRIM(stop_lon), ',', '.') AS DECIMAL(9,6)),
       CAST(TRIM(location_type) AS SIGNED),
       NULLIF(TRIM(parent_station), ''),
       NULLIF(TRIM(platform_code), '')
FROM (
    SELECT b.*, ROW_NUMBER() OVER (PARTITION BY stop_id ORDER BY LoadTs) AS rn
    FROM BRONZE.Stops b
) x
WHERE rn = 1;

-- ---------- Trips ----------
-- trip_headsign: 29 rijen eindigen op ' XXXX...' (padding): wegknippen
-- Niet overgenomen: direction_id, shape_id, wheelchair_accessible (leeg of 'n/a')
DROP TABLE IF EXISTS SILVER.Trips;
CREATE TABLE SILVER.Trips (
    TripId        VARCHAR(70) PRIMARY KEY,
    RouteId       VARCHAR(30),
    ServiceId     VARCHAR(30),
    TripHeadsign  VARCHAR(100),
    TripShortName VARCHAR(10),
    BlockId       VARCHAR(10),
    BikesAllowed  TINYINT
);
INSERT INTO SILVER.Trips
SELECT TRIM(trip_id), TRIM(route_id), TRIM(service_id),
       NULLIF(TRIM(REGEXP_REPLACE(trip_headsign, ' X{3,}$', '')), ''),
       NULLIF(TRIM(trip_short_name), ''),
       NULLIF(TRIM(block_id), ''),
       CAST(NULLIF(TRIM(bikes_allowed), '') AS SIGNED)
FROM BRONZE.Trips;

-- ---------- CalendarDates ----------
-- 'calendar' niet overgenomen: alle weekdagen staan op 0
-- Enkel calendar_dates bevat de echte rijdagen
DROP TABLE IF EXISTS SILVER.CalendarDates;
CREATE TABLE SILVER.CalendarDates (
    ServiceId     VARCHAR(30),
    ServiceDate   DATE,
    ExceptionType TINYINT,
    PRIMARY KEY (ServiceId, ServiceDate)
);
INSERT INTO SILVER.CalendarDates
SELECT TRIM(service_id),
       STR_TO_DATE(TRIM(`date`), '%Y%m%d'),
       CAST(TRIM(exception_type) AS SIGNED)
FROM BRONZE.CalendarDates;

-- ---------- StopTimes ----------
-- Tijden kunnen > 24:00:00 zijn (max 35:xx). TIME_TO_SEC werkt tot 838:59:59
-- ArrivalSeconds = seconden sinds begin dienstdag (kan > 86400)
-- ArrivalDayOffset = 0 of 1: aankomst valt na middernacht
-- Niet overgenomen: shape_dist_traveled, stop_headsign (leeg)
DROP TABLE IF EXISTS SILVER.StopTimes;
CREATE TABLE SILVER.StopTimes (
    TripId           VARCHAR(70),
    StopSequence     SMALLINT,
    StopId           VARCHAR(40),
    ArrivalSeconds   INT,
    DepartureSeconds INT,
    ArrivalDayOffset TINYINT,
    PickupType       TINYINT,
    DropOffType      TINYINT,
    PRIMARY KEY (TripId, StopSequence)
);
INSERT INTO SILVER.StopTimes
SELECT TRIM(trip_id),
       CAST(TRIM(stop_sequence) AS SIGNED),
       TRIM(stop_id),
       TIME_TO_SEC(TRIM(arrival_time)),
       TIME_TO_SEC(TRIM(departure_time)),
       TIME_TO_SEC(TRIM(arrival_time)) DIV 86400,
       CAST(TRIM(pickup_type) AS SIGNED),
       CAST(TRIM(drop_off_type) AS SIGNED)
FROM BRONZE.StopTimes;

-- ---------- Transfers ----------
-- min_transfer_time bevat vuil ('true', 'one'): NULL; '300,0' / '1.0' -> 300 / 1
-- to_trip_id is de laatste kolom: '\r' verwijderen
DROP TABLE IF EXISTS SILVER.Transfers;
CREATE TABLE SILVER.Transfers (
    FromStopId      VARCHAR(40),
    ToStopId        VARCHAR(40),
    TransferType    TINYINT,
    MinTransferTime INT,
    FromTripId      VARCHAR(70),
    ToTripId        VARCHAR(70)
);
INSERT INTO SILVER.Transfers
SELECT DISTINCT TRIM(from_stop_id), TRIM(to_stop_id),
       CAST(TRIM(transfer_type) AS SIGNED),
       CASE WHEN TRIM(min_transfer_time) REGEXP '^[0-9]+([,.]0)?$'
            THEN CAST(SUBSTRING_INDEX(REPLACE(TRIM(min_transfer_time), ',', '.'), '.', 1) AS UNSIGNED)
       END,
       NULLIF(TRIM(REPLACE(from_trip_id, '\r', '')), ''),
       NULLIF(TRIM(REPLACE(to_trip_id,   '\r', '')), '')
FROM BRONZE.Transfers;

SELECT COUNT(*) FROM SILVER.Transfers;

-- ---------- Translations ----------
-- record_id/record_sub_id niet overgenomen (leeg of 'n/a')
-- Koppeling later via FieldValue (de Franse tekst)
-- translation is de laatste kolom: '\r' verwijderen
DROP TABLE IF EXISTS SILVER.Translations;
CREATE TABLE SILVER.Translations (
    TranslationId INT AUTO_INCREMENT PRIMARY KEY,
    TableName     VARCHAR(20),
    FieldName     VARCHAR(30),
    FieldValue    VARCHAR(100),
    Language      CHAR(2),
    Translation   VARCHAR(100)
);
INSERT INTO SILVER.Translations (TableName, FieldName, FieldValue, Language, Translation)
SELECT TRIM(table_name), TRIM(field_name), TRIM(field_value), TRIM(language),
       TRIM(REPLACE(translation, '\r', ''))
FROM BRONZE.Translations;

-- Controle 2: Bronze vs Silver
-- Verwacht: Routes 1542 -> 1501, Stops 2923 -> 2891, rest gelijk
SELECT 'Routes' T, (SELECT COUNT(*) FROM BRONZE.Routes) B, (SELECT COUNT(*) FROM SILVER.Routes) S
UNION ALL SELECT 'Stops',         (SELECT COUNT(*) FROM BRONZE.Stops),         (SELECT COUNT(*) FROM SILVER.Stops)
UNION ALL SELECT 'Trips',         (SELECT COUNT(*) FROM BRONZE.Trips),         (SELECT COUNT(*) FROM SILVER.Trips)
UNION ALL SELECT 'CalendarDates', (SELECT COUNT(*) FROM BRONZE.CalendarDates), (SELECT COUNT(*) FROM SILVER.CalendarDates)
UNION ALL SELECT 'StopTimes',     (SELECT COUNT(*) FROM BRONZE.StopTimes),     (SELECT COUNT(*) FROM SILVER.StopTimes)
UNION ALL SELECT 'Transfers',     (SELECT COUNT(*) FROM BRONZE.Transfers),     (SELECT COUNT(*) FROM SILVER.Transfers)
UNION ALL SELECT 'Translations',  (SELECT COUNT(*) FROM BRONZE.Translations),  (SELECT COUNT(*) FROM SILVER.Translations);

-- ============================================================
-- STAP 3: ARCHIVE.RejectedRows
-- Auditspoor van wat Silver weglaat of aanpast. RawRow = ruwe Bronze-rij als JSON
-- ============================================================
CREATE TABLE IF NOT EXISTS ARCHIVE.RejectedRows (
    RejectId    BIGINT AUTO_INCREMENT PRIMARY KEY,
    SourceTable VARCHAR(50),
    BusinessKey VARCHAR(200),
    Reason      VARCHAR(200),
    RawRow      JSON,
    RejectedTs  DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- Herhaalbaar. "RejectId > 0" omzeilt MySQL safe-update-modus (fout 1175)
DELETE FROM ARCHIVE.RejectedRows
WHERE RejectId > 0
  AND SourceTable IN ('Routes','Stops','Transfers','Trips');

-- Routes: dubbele route_id (rn > 1)
INSERT INTO ARCHIVE.RejectedRows (SourceTable, BusinessKey, Reason, RawRow)
SELECT 'Routes', route_id, 'Duplicaat route_id (rn > 1)',
       JSON_OBJECT('agency_id', agency_id, 'route_color', route_color,
                   'route_id', route_id, 'route_long_name', route_long_name,
                   'route_short_name', route_short_name, 'route_type', route_type)
FROM (
    SELECT b.*, ROW_NUMBER() OVER (PARTITION BY route_id ORDER BY LoadTs) AS rn
    FROM BRONZE.Routes b
) x
WHERE rn > 1;

-- Stops: dubbele stop_id (rn > 1)
INSERT INTO ARCHIVE.RejectedRows (SourceTable, BusinessKey, Reason, RawRow)
SELECT 'Stops', stop_id, 'Duplicaat stop_id (rn > 1)',
       JSON_OBJECT('stop_id', stop_id, 'stop_name', stop_name,
                   'stop_lat', stop_lat, 'stop_lon', stop_lon,
                   'location_type', location_type, 'parent_station', parent_station,
                   'platform_code', platform_code)
FROM (
    SELECT b.*, ROW_NUMBER() OVER (PARTITION BY stop_id ORDER BY LoadTs) AS rn
    FROM BRONZE.Stops b
) x
WHERE rn > 1;

-- Transfers: ongeldige min_transfer_time (rij blijft in Silver, waarde = NULL)
INSERT INTO ARCHIVE.RejectedRows (SourceTable, BusinessKey, Reason, RawRow)
SELECT 'Transfers', CONCAT(from_stop_id, ' -> ', to_stop_id),
       CONCAT('Ongeldige min_transfer_time: ', COALESCE(min_transfer_time, 'NULL'), ' (Silver = NULL)'),
       JSON_OBJECT('from_stop_id', from_stop_id, 'to_stop_id', to_stop_id,
                   'min_transfer_time', min_transfer_time, 'transfer_type', transfer_type)
FROM BRONZE.Transfers
WHERE TRIM(COALESCE(min_transfer_time, '')) NOT REGEXP '^[0-9]+([,.]0)?$';

-- Trips: route_id bestaat niet in Routes (rij blijft in Silver)
INSERT INTO ARCHIVE.RejectedRows (SourceTable, BusinessKey, Reason, RawRow)
SELECT 'Trips', t.trip_id, CONCAT('Onbekende route_id: ', t.route_id, ' (rij behouden)'),
       JSON_OBJECT('trip_id', t.trip_id, 'route_id', t.route_id, 'service_id', t.service_id)
FROM BRONZE.Trips t
LEFT JOIN SILVER.Routes r ON r.RouteId = TRIM(t.route_id) COLLATE utf8mb4_0900_ai_ci
WHERE r.RouteId IS NULL;

-- ============================================================
-- STAP 4: Controles
-- ============================================================
-- Verwacht: Routes 41, Stops 32, Transfers 5, Trips 36
SELECT SourceTable, Reason, COUNT(*) AS Aantal
FROM ARCHIVE.RejectedRows
GROUP BY SourceTable, Reason
ORDER BY SourceTable;

-- Opschoning geslaagd? (verwacht 0)
SELECT COUNT(*) AS HeadsignMetX      FROM SILVER.Trips     WHERE TripHeadsign LIKE '%XXX%';
SELECT COUNT(*) AS TransfersTripIdCR FROM SILVER.Transfers WHERE ToTripId LIKE '%\r%';

-- Tijden na middernacht (verwacht: MaxSec < 172800, NaMiddernacht > 0)
SELECT MAX(ArrivalSeconds) AS MaxSec, SUM(ArrivalSeconds >= 86400) AS NaMiddernacht FROM SILVER.StopTimes;

-- Referentiële integriteit
SELECT COUNT(*) AS TripsZonderRoute   FROM SILVER.Trips t     LEFT JOIN SILVER.Routes r ON r.RouteId = t.RouteId WHERE r.RouteId IS NULL;            -- 36
SELECT COUNT(*) AS StopTimesZonderStop FROM SILVER.StopTimes s LEFT JOIN SILVER.Stops p ON p.StopId = s.StopId   WHERE p.StopId IS NULL;            -- 0
SELECT COUNT(*) AS TripsZonderKalender FROM SILVER.Trips t     WHERE NOT EXISTS (SELECT 1 FROM SILVER.CalendarDates c WHERE c.ServiceId = t.ServiceId); -- 0