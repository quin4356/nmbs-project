-- =====================================================================
-- dwh_script.sql
-- Volgorde: dimensies -> planningsfeiten -> bronze-load -> mapping
--           -> rejectedrows -> fact_delay
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. Database aanmaken (als ze nog niet bestaat)
-- ---------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS dwh;
USE dwh;

-- ---------------------------------------------------------------------
-- 1. dim_time: 1 rij per minuut van de dag (1440 rijen).
--    Markeert ochtendpiek (06:01-08:59) en avondpiek (16:01-17:59).
--    INSERT IGNORE: veilig om opnieuw te draaien.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dwh.dim_time (
  TimeKey       SMALLINT PRIMARY KEY,
  TimeLabel     CHAR(5),
  Hour          TINYINT,
  Minute        TINYINT,
  IsMorningPeak TINYINT,
  IsEveningPeak TINYINT,
  IsPeak        TINYINT,
  PeriodName    VARCHAR(15)
);

SET SESSION cte_max_recursion_depth = 2000;
INSERT IGNORE INTO dwh.dim_time
WITH RECURSIVE n AS (SELECT 0 AS k UNION ALL SELECT k + 1 FROM n WHERE k < 1439)
SELECT k, TIME_FORMAT(SEC_TO_TIME(k*60), '%H:%i'), k DIV 60, k % 60,
       k BETWEEN 361 AND 539,
       k BETWEEN 961 AND 1079,
       k BETWEEN 361 AND 539 OR k BETWEEN 961 AND 1079,
       CASE WHEN k BETWEEN 361 AND 539 THEN 'Ochtendpiek'
            WHEN k BETWEEN 961 AND 1079 THEN 'Avondpiek'
            ELSE 'Daluren' END
FROM n;

-- ---------------------------------------------------------------------
-- 2. dim_date: 1 rij per dag, 2026-2027 (730 rijen).
--    INSERT IGNORE: veilig om opnieuw te draaien.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dwh.dim_date (
  DateKey    INT PRIMARY KEY,
  FullDate   DATE NOT NULL,
  Year       SMALLINT,
  Quarter    TINYINT,
  Month      TINYINT,
  MonthName  VARCHAR(10),
  WeekOfYear TINYINT,
  DayOfMonth TINYINT,
  DayOfWeek  TINYINT,
  DayName    VARCHAR(10),
  IsWeekend  TINYINT,
  IsHoliday  TINYINT NOT NULL DEFAULT 0
);

SET SESSION cte_max_recursion_depth = 1000;
INSERT IGNORE INTO dwh.dim_date
  (DateKey, FullDate, Year, Quarter, Month, MonthName, WeekOfYear,
   DayOfMonth, DayOfWeek, DayName, IsWeekend)
WITH RECURSIVE d AS (SELECT DATE '2026-01-01' AS dt UNION ALL SELECT dt + INTERVAL 1 DAY FROM d WHERE dt < '2027-12-31')
SELECT DATE_FORMAT(dt,'%Y%m%d'), dt, YEAR(dt), QUARTER(dt), MONTH(dt),
       ELT(MONTH(dt),'Januari','Februari','Maart','April','Mei','Juni','Juli','Augustus','September','Oktober','November','December'),
       WEEK(dt,3), DAY(dt), WEEKDAY(dt)+1,
       ELT(WEEKDAY(dt)+1,'Maandag','Dinsdag','Woensdag','Donderdag','Vrijdag','Zaterdag','Zondag'),
       WEEKDAY(dt) >= 5
FROM d;


UPDATE dwh.dim_date SET IsHoliday = 1
WHERE FullDate IN (
  '2026-01-01','2026-04-06','2026-05-01','2026-05-14','2026-05-25',
  '2026-07-21','2026-08-15','2026-11-01','2026-11-11','2026-12-25',
  '2027-01-01','2027-03-29','2027-05-01','2027-05-06','2027-05-17',
  '2027-07-21','2027-08-15','2027-11-01','2027-11-11','2027-12-25'
);


-- ---------------------------------------------------------------------
-- 3. dim_punctuality: 6 vaste klassen (Punctueel <=300s ... Geschrapt).
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dwh.dim_punctuality (
  PunctualityKey  TINYINT PRIMARY KEY,
  PunctualityName VARCHAR(15) NOT NULL,
  MinDelaySec     INT NULL,
  MaxDelaySec     INT NULL
);

INSERT INTO dwh.dim_punctuality VALUES
(1,'Punctueel',-999999,300),
(2,'Klein',301,600),
(3,'Matig',601,1800),
(4,'Groot',1801,999999),
(5,'Geen gegevens',NULL,NULL),
(6,'Geschrapt',NULL,NULL)
ON DUPLICATE KEY UPDATE PunctualityName = VALUES(PunctualityName),
  MinDelaySec = VALUES(MinDelaySec), MaxDelaySec = VALUES(MaxDelaySec);

-- ---------------------------------------------------------------------
-- 4. dim_stop: haltes uit silver.stops.
--    Upsert: nieuwe haltes toevoegen, bestaande bijwerken (keys blijven).
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dwh.dim_stop (
  StopKey       INT AUTO_INCREMENT PRIMARY KEY,
  StopId        VARCHAR(40) NOT NULL UNIQUE,
  StopName      VARCHAR(100),
  StopLat       DECIMAL(9,6),
  StopLon       DECIMAL(9,6),
  LocationType  TINYINT,
  ParentStation VARCHAR(40),
  PlatformCode  VARCHAR(10),
  StationId     VARCHAR(40),
  StationName   VARCHAR(100),
  StationNameNL VARCHAR(100)
);

INSERT INTO dwh.dim_stop (StopId, StopName, StopLat, StopLon, LocationType, ParentStation, PlatformCode)
SELECT StopId, StopName, StopLat, StopLon, LocationType, ParentStation, PlatformCode
FROM silver.stops
ON DUPLICATE KEY UPDATE
  StopName = VALUES(StopName), StopLat = VALUES(StopLat), StopLon = VALUES(StopLon),
  LocationType = VALUES(LocationType), ParentStation = VALUES(ParentStation),
  PlatformCode = VALUES(PlatformCode);

UPDATE dwh.dim_stop d
LEFT JOIN dwh.dim_stop p ON p.StopId = d.ParentStation
SET d.StationId   = COALESCE(p.StopId, d.StopId),
    d.StationName = COALESCE(p.StopName, d.StopName)
WHERE d.StopKey > 0;
-- ---------------------------------------------------------------------
-- 5. dim_route: lijnen uit silver.routes. Upsert.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dwh.dim_route (
  RouteKey       INT AUTO_INCREMENT PRIMARY KEY,
  RouteId        VARCHAR(30) NOT NULL UNIQUE,
  AgencyId       VARCHAR(20),
  RouteShortName VARCHAR(10),
  RouteLongName  VARCHAR(100),
  RouteType      TINYINT,
  RouteColor     CHAR(6)
);

INSERT INTO dwh.dim_route (RouteId, AgencyId, RouteShortName, RouteLongName, RouteType, RouteColor)
SELECT RouteId, AgencyId, RouteShortName, RouteLongName, RouteType, RouteColor
FROM silver.routes
ON DUPLICATE KEY UPDATE
  AgencyId = VALUES(AgencyId), RouteShortName = VALUES(RouteShortName),
  RouteLongName = VALUES(RouteLongName), RouteType = VALUES(RouteType),
  RouteColor = VALUES(RouteColor);

-- ---------------------------------------------------------------------
-- 6. dim_trip: ritten uit silver.trips. Upsert.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dwh.dim_trip (
  TripKey       INT AUTO_INCREMENT PRIMARY KEY,
  TripId        VARCHAR(70) NOT NULL UNIQUE,
  ServiceId     VARCHAR(30),
  TripHeadsign  VARCHAR(100),
  TripShortName VARCHAR(10),
  BlockId       VARCHAR(10),
  BikesAllowed  TINYINT
);

INSERT INTO dwh.dim_trip (TripId, ServiceId, TripHeadsign, TripShortName, BlockId, BikesAllowed)
SELECT TripId, ServiceId, TripHeadsign, TripShortName, BlockId, BikesAllowed
FROM silver.trips
ON DUPLICATE KEY UPDATE
  ServiceId = VALUES(ServiceId), TripHeadsign = VALUES(TripHeadsign),
  TripShortName = VALUES(TripShortName), BlockId = VALUES(BlockId),
  BikesAllowed = VALUES(BikesAllowed);

-- ---------------------------------------------------------------------
-- 7. fact_stop_times: geplande haltetijden per rit (drop + herbouw).
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dwh.fact_stop_times;
CREATE TABLE dwh.fact_stop_times (
  TripKey          INT      NOT NULL,
  StopSequence     SMALLINT NOT NULL,
  StopKey          INT      NOT NULL,
  RouteKey         INT      NULL,
  ArrivalTimeKey   SMALLINT NULL,
  DepartureTimeKey SMALLINT NULL,
  ArrivalSeconds   INT      NULL,
  DepartureSeconds INT      NULL,
  ArrivalDayOffset TINYINT  NULL,
  PickupType       TINYINT  NULL,
  DropOffType      TINYINT  NULL,
  PRIMARY KEY (TripKey, StopSequence),
  FOREIGN KEY (TripKey)          REFERENCES dwh.dim_trip(TripKey),
  FOREIGN KEY (StopKey)          REFERENCES dwh.dim_stop(StopKey),
  FOREIGN KEY (RouteKey)         REFERENCES dwh.dim_route(RouteKey),
  FOREIGN KEY (ArrivalTimeKey)   REFERENCES dwh.dim_time(TimeKey),
  FOREIGN KEY (DepartureTimeKey) REFERENCES dwh.dim_time(TimeKey)
);

INSERT INTO dwh.fact_stop_times
SELECT t.TripKey, st.StopSequence, s.StopKey, r.RouteKey,
       (st.ArrivalSeconds % 86400) DIV 60,
       (st.DepartureSeconds % 86400) DIV 60,
       st.ArrivalSeconds, st.DepartureSeconds, st.ArrivalDayOffset,
       st.PickupType, st.DropOffType
FROM silver.stoptimes st
JOIN dwh.dim_trip t ON t.TripId = st.TripId
JOIN dwh.dim_stop s ON s.StopId = st.StopId
JOIN silver.trips tr ON tr.TripId = st.TripId
LEFT JOIN dwh.dim_route r ON r.RouteId = tr.RouteId;

-- ---------------------------------------------------------------------
-- 8. bridge_trip_date: op welke dagen rijdt welke rit (drop + herbouw).
--    Moet VOOR map_realtime_trip staan (die gebruikt deze tabel).
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dwh.bridge_trip_date;
CREATE TABLE dwh.bridge_trip_date (
  TripKey INT NOT NULL,
  DateKey INT NOT NULL,
  PRIMARY KEY (TripKey, DateKey),
  FOREIGN KEY (TripKey) REFERENCES dwh.dim_trip(TripKey),
  FOREIGN KEY (DateKey) REFERENCES dwh.dim_date(DateKey)
);

INSERT INTO dwh.bridge_trip_date
SELECT t.TripKey, CAST(DATE_FORMAT(c.ServiceDate, '%Y%m%d') AS UNSIGNED)
FROM dwh.dim_trip t
JOIN silver.calendardates c ON c.ServiceId = t.ServiceId
WHERE c.ExceptionType = 1;

-- ---------------------------------------------------------------------
-- 9. fact_transfer: overstapregels tussen haltes/ritten (drop + herbouw).
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dwh.fact_transfer;
CREATE TABLE dwh.fact_transfer (
  FromStopKey    INT NOT NULL,
  ToStopKey      INT NOT NULL,
  FromTripKey    INT NULL,
  ToTripKey      INT NULL,
  MinTransferSec INT NULL,
  FOREIGN KEY (FromStopKey) REFERENCES dwh.dim_stop(StopKey),
  FOREIGN KEY (ToStopKey)   REFERENCES dwh.dim_stop(StopKey),
  FOREIGN KEY (FromTripKey) REFERENCES dwh.dim_trip(TripKey),
  FOREIGN KEY (ToTripKey)   REFERENCES dwh.dim_trip(TripKey)
);

INSERT INTO dwh.fact_transfer
SELECT fs.StopKey, ts.StopKey, ft.TripKey, tt.TripKey, x.MinTransferTime
FROM silver.transfers x
JOIN dwh.dim_stop fs ON fs.StopId = x.FromStopId
JOIN dwh.dim_stop ts ON ts.StopId = x.ToStopId
LEFT JOIN dwh.dim_trip ft ON ft.TripId = x.FromTripId
LEFT JOIN dwh.dim_trip tt ON tt.TripId = x.ToTripId;

-- ---------------------------------------------------------------------
-- 10. Bronze-load: nieuwe realtime-snapshots van staging naar bronze.
--     INSERT IGNORE: reeds geladen rijen (zelfde PK) worden overgeslagen.
-- ---------------------------------------------------------------------
INSERT IGNORE INTO bronze.realtime_stop_updates
SELECT *, CURRENT_TIMESTAMP FROM nmbs_staging.realtime_stop_updates;

-- ---------------------------------------------------------------------
-- 11. map_realtime_trip: koppelt realtime rit-ID + rijdatum aan TripKey.
--     Eerst exacte TripId-match, anders zelfde prefix (zonder laatste
--     8 tekens) + rit rijdt op die datum (bridge_trip_date).
--     TripKey NULL = rit niet in planning. Mag gedropt worden (hulptabel).
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dwh.map_realtime_trip;
CREATE TABLE dwh.map_realtime_trip AS
SELECT r.trip_id, r.start_date,
       COALESCE(MAX(te.TripKey), MAX(tp.TripKey)) AS TripKey
FROM (SELECT DISTINCT trip_id, start_date FROM bronze.realtime_stop_updates) r
LEFT JOIN dwh.dim_trip te ON te.TripId = r.trip_id
LEFT JOIN (dwh.dim_trip tp JOIN dwh.bridge_trip_date b ON b.TripKey = tp.TripKey)
       ON te.TripKey IS NULL
      AND tp.TripId LIKE CONCAT(LEFT(r.trip_id, CHAR_LENGTH(r.trip_id) - 8), '%')
      AND b.DateKey = CAST(r.start_date AS UNSIGNED)
GROUP BY r.trip_id, r.start_date;

ALTER TABLE dwh.map_realtime_trip ADD PRIMARY KEY (trip_id, start_date);

-- ---------------------------------------------------------------------
-- 12. rejectedrows: log ritten zonder planning (geen TripKey in mapping).
--     Voegt alleen nieuwe toe; ruimt oude logs op van ritten die nu wel
--     een match hebben.
-- ---------------------------------------------------------------------
INSERT INTO archive.rejectedrows (SourceTable, BusinessKey, Reason, RawRow)
SELECT DISTINCT 'realtime_stop_updates', m.trip_id,
       'Rit niet in planning (rij niet in fact_delay)', NULL
FROM dwh.map_realtime_trip m
WHERE m.TripKey IS NULL
  AND NOT EXISTS (SELECT 1 FROM archive.rejectedrows a
                  WHERE a.SourceTable = 'realtime_stop_updates' AND a.BusinessKey = m.trip_id);

DELETE a FROM archive.rejectedrows a
JOIN dwh.map_realtime_trip m ON m.trip_id = a.BusinessKey AND m.TripKey IS NOT NULL
WHERE a.SourceTable = 'realtime_stop_updates';

-- ---------------------------------------------------------------------
-- 13. fact_delay: realtime vertragingen per snapshot/rit/rijdag/halte.
--     NOOIT droppen (historiek). CREATE IF NOT EXISTS + INSERT IGNORE.
--     Gebruikt map_realtime_trip om de juiste TripKey te vinden.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dwh.fact_delay (
  FeedTimestamp        BIGINT   NOT NULL,
  DateKey              INT      NOT NULL,
  StopSequence         INT      NOT NULL,
  TripKey              INT      NOT NULL,
  StopKey              INT      NOT NULL,
  RouteKey             INT      NULL,
  TimeKey              SMALLINT NULL,
  PunctualityKey       TINYINT  NOT NULL,
  ScheduleRelationship TINYINT  NULL,
  ArrivalDelaySec      INT      NULL,
  DepartureDelaySec    INT      NULL,
  EffectiveArrival     DATETIME NULL,
  EffectiveDeparture   DATETIME NULL,
  PRIMARY KEY (FeedTimestamp, TripKey, DateKey, StopSequence),
  FOREIGN KEY (DateKey)        REFERENCES dwh.dim_date(DateKey),
  FOREIGN KEY (TimeKey)        REFERENCES dwh.dim_time(TimeKey),
  FOREIGN KEY (StopKey)        REFERENCES dwh.dim_stop(StopKey),
  FOREIGN KEY (RouteKey)       REFERENCES dwh.dim_route(RouteKey),
  FOREIGN KEY (TripKey)        REFERENCES dwh.dim_trip(TripKey),
  FOREIGN KEY (PunctualityKey) REFERENCES dwh.dim_punctuality(PunctualityKey)
);

INSERT IGNORE INTO dwh.fact_delay
SELECT r.feed_timestamp,
       CAST(r.start_date AS UNSIGNED),
       r.stop_sequence,
       t.TripKey, s.StopKey, rt.RouteKey,
       HOUR(r.planned)*60 + MINUTE(r.planned),
       CASE WHEN r.stop_relationship = 1 THEN 6  -- Geschrapt (SKIPPED); 2 = NO_DATA valt onder 'Geen gegevens'
            WHEN COALESCE(r.arrival_delay, r.departure_delay) IS NULL THEN 5  -- Geen gegevens
            WHEN COALESCE(r.arrival_delay, r.departure_delay) <= 300  THEN 1  -- Punctueel
            WHEN COALESCE(r.arrival_delay, r.departure_delay) <= 600  THEN 2  -- Klein
            WHEN COALESCE(r.arrival_delay, r.departure_delay) <= 1800 THEN 3  -- Matig
            ELSE 4 END,  -- Groot
       r.stop_relationship,
       r.arrival_delay, r.departure_delay,
       FROM_UNIXTIME(r.arrival_time),
       FROM_UNIXTIME(r.departure_time)
FROM (SELECT b.*, FROM_UNIXTIME(COALESCE(arrival_time - arrival_delay,
                                         departure_time - departure_delay)) AS planned
      FROM bronze.realtime_stop_updates b) r
JOIN dwh.map_realtime_trip m ON m.trip_id = r.trip_id AND m.start_date = r.start_date
JOIN dwh.dim_trip t ON t.TripKey = m.TripKey
JOIN dwh.dim_stop s ON s.StopId = r.stop_id
JOIN dwh.dim_date d ON d.DateKey = CAST(r.start_date AS UNSIGNED)
JOIN silver.trips st ON st.TripId = t.TripId
LEFT JOIN dwh.dim_route rt ON rt.RouteId = st.RouteId;



-- ---------------------------------------------------------------------
-- 14. vw_delay_laatste: per halte enkel de laatste waarneming met gegevens.
--     Power BI gebruikt deze view voor gemiddelden en percentages.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW dwh.vw_delay_laatste AS
SELECT x.* FROM (
  SELECT f.*, ROW_NUMBER() OVER (PARTITION BY TripKey, DateKey, StopSequence
                                 ORDER BY FeedTimestamp DESC) AS rn
  FROM dwh.fact_delay f
  WHERE PunctualityKey <> 5
) x
WHERE x.rn = 1;
