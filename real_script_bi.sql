-- =====================================================================
-- real_script_bi.sql
-- Realtime-tabellen: nmbs_staging (ruw uit JSON) en bronze (historiek).
-- Herhaalbaar: CREATE TABLE IF NOT EXISTS, nooit droppen (historiek).
-- Uitvoeren VOOR load_realtime.py en dwh_script.sql.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS nmbs_staging;
CREATE DATABASE IF NOT EXISTS bronze;

-- ---------------------------------------------------------------------
-- 1. Staging: 1 rij per halte-update per snapshot (gevuld door load_realtime.py)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS nmbs_staging.realtime_stop_updates (
  feed_timestamp      BIGINT       NOT NULL,
  bestandsnaam        VARCHAR(100) NOT NULL,
  entity_id           VARCHAR(150) NULL,
  trip_id             VARCHAR(100) NOT NULL,
  start_date          CHAR(8)      NOT NULL,
  start_time          VARCHAR(8)   NULL,
  trip_relationship   TINYINT      NULL,
  trip_timestamp      BIGINT       NULL,
  stop_sequence       INT          NOT NULL,
  stop_id             VARCHAR(50)  NOT NULL,
  stop_relationship   TINYINT      NULL,
  arrival_time        BIGINT       NULL,
  arrival_delay       INT          NULL,
  departure_time      BIGINT       NULL,
  departure_delay     INT          NULL,
  PRIMARY KEY (feed_timestamp, trip_id, start_date, stop_sequence)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- 2. Bronze: zelfde kolommen + LoadTs (laadmoment). Bewaart alle snapshots.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bronze.realtime_stop_updates (
  feed_timestamp      BIGINT       NOT NULL,
  bestandsnaam        VARCHAR(100) NOT NULL,
  entity_id           VARCHAR(150) NULL,
  trip_id             VARCHAR(100) NOT NULL,
  start_date          CHAR(8)      NOT NULL,
  start_time          VARCHAR(8)   NULL,
  trip_relationship   TINYINT      NULL,
  trip_timestamp      BIGINT       NULL,
  stop_sequence       INT          NOT NULL,
  stop_id             VARCHAR(50)  NOT NULL,
  stop_relationship   TINYINT      NULL,
  arrival_time        BIGINT       NULL,
  arrival_delay       INT          NULL,
  departure_time      BIGINT       NULL,
  departure_delay     INT          NULL,
  LoadTs              TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (feed_timestamp, trip_id, start_date, stop_sequence)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- 3. Controle (tellingen)
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM nmbs_staging.realtime_stop_updates) AS staging,
       (SELECT COUNT(*) FROM bronze.realtime_stop_updates)       AS bronze;