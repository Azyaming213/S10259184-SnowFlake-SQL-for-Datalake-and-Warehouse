--Set Context
USE ROLE training_role;
ALTER SESSION SET QUERY_TAG='CHEETAH- Assignment: Working with External Table in Data Lake';
USE WAREHOUSE CHEETAH_WH;
ALTER WAREHOUSE CHEETAH_WH SET WAREHOUSE_SIZE='XSMALL';
USE DATABASE CHEETAH_DB;
USE SCHEMA RAW;

-- Verify CLASS_STAGE Exists
SHOW STAGES LIKE 'CLASS_STAGE' IN SCHEMA RAW;

--Create File Format (with NULL Handling)
CREATE OR REPLACE FILE FORMAT RAW.ONTIME_REPORTING_CSV_V2
TYPE = CSV
SKIP_HEADER = 1
FIELD_DELIMITER = ','
FIELD_OPTIONALLY_ENCLOSED_BY = '"'
NULL_IF = ('\\N', 'NULL', '', 'null')
EMPTY_FIELD_AS_NULL = TRUE
ERROR_ON_COLUMN_COUNT_MISMATCH = FALSE
COMPRESSION = 'GZIP';

-- STEP 4: Create Stored Procedure to Unload CSV
CREATE OR REPLACE PROCEDURE RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV(
    FOLDER VARCHAR,
    YEAR VARCHAR,
    QUARTER VARCHAR,
    MONTH VARCHAR
)
RETURNS STRING
LANGUAGE SQL
COMMENT = 'Assignment: Unload ONTIME_REPORTING data to CLASS_STAGE'
AS
$$
DECLARE 
    FILE_PREFIX STRING;
    MONTH_NUM INT;
BEGIN
    FILE_PREFIX := YEAR || QUARTER || MONTH || '_OTP';
    MONTH_NUM := SUBSTRING(MONTH, 2)::INT;
    
    EXECUTE IMMEDIATE '
    COPY INTO @RAW.CLASS_STAGE/' || FOLDER || '/' || YEAR || '/' || QUARTER || '/' || MONTH || '/
    FROM (
        SELECT *
        FROM RAW.ONTIME_REPORTING
        WHERE YEAR = ' || YEAR || '
          AND QUARTER = ' || SUBSTRING(QUARTER, 2, 1) || '
          AND MONTH = ' || MONTH_NUM || '
    )
    FILE_FORMAT = (FORMAT_NAME = ''RAW.ONTIME_REPORTING_CSV_V2'')
    HEADER = TRUE
    OVERWRITE = TRUE
    MAX_FILE_SIZE = 16777216
    ';
    
    RETURN 'Successfully loaded ' || FILE_PREFIX || ' to CLASS_STAGE/' || FOLDER || '/' || YEAR || '/' || QUARTER || '/' || MONTH || '/';
END;
$$;

SHOW PROCEDURES LIKE 'ASG_UNLOAD_ONTIME_REPORTING_CSV' IN SCHEMA RAW;

-- STEP 5: Load Q3 Data (2018-2021, M7-M9)
-- 2018
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2018','Q3','M7');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2018','Q3','M8');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2018','Q3','M9');

-- 2019
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2019','Q3','M7');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2019','Q3','M8');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2019','Q3','M9');

-- 2020
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2020','Q3','M7');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2020','Q3','M8');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2020','Q3','M9');

-- 2021
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2021','Q3','M7');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2021','Q3','M8');
CALL RAW.ASG_UNLOAD_ONTIME_REPORTING_CSV('ASG','2021','Q3','M9');

LIST @RAW.CLASS_STAGE/ASG/;

-- STEP 6: Switch to CONFORMED Schema
USE SCHEMA CONFORMED;

-- STEP 7: Drop Invalid / Existing External Tables
DROP EXTERNAL TABLE IF EXISTS CONFORMED.EXTERNAL_ONTIME_REPORTING_NO_PART;
DROP EXTERNAL TABLE IF EXISTS CONFORMED.EXTERNAL_ONTIME_REPORTING;
DROP EXTERNAL TABLE IF EXISTS CONFORMED.EXT_ASG;
DROP EXTERNAL TABLE IF EXISTS CONFORMED.EXT_ASGFINCH;

SHOW EXTERNAL TABLES IN SCHEMA CONFORMED;

-- STEP 8: Create External Table WITHOUT Partitions
CREATE EXTERNAL TABLE CONFORMED.EXTERNAL_ONTIME_REPORTING_NO_PART
(
    year INT AS (CASE WHEN VALUE:c1::STRING = '\\N' THEN NULL ELSE VALUE:c1::INT END),
    quarter INT AS (CASE WHEN VALUE:c2::STRING = '\\N' THEN NULL ELSE VALUE:c2::INT END),
    month INT AS (CASE WHEN VALUE:c3::STRING = '\\N' THEN NULL ELSE VALUE:c3::INT END),
    day_of_month INT AS (CASE WHEN VALUE:c4::STRING = '\\N' THEN NULL ELSE VALUE:c4::INT END),
    day_of_week INT AS (CASE WHEN VALUE:c5::STRING = '\\N' THEN NULL ELSE VALUE:c5::INT END),
    fl_date DATE AS (CASE WHEN VALUE:c6::STRING = '\\N' THEN NULL ELSE VALUE:c6::DATE END),
    op_carrier STRING AS (VALUE:c9::STRING),
    tail_num STRING AS (VALUE:c11::STRING),
    origin STRING AS (VALUE:c15::STRING),
    origin_city_name STRING AS (VALUE:c16::STRING),
    origin_state_abr STRING AS (VALUE:c17::STRING),
    dest STRING AS (VALUE:c24::STRING),
    dest_city_name STRING AS (VALUE:c25::STRING),
    dest_state_abr STRING AS (VALUE:c26::STRING),
    dep_time STRING AS (VALUE:c31::STRING),
    dep_delay INT AS (CASE WHEN VALUE:c32::STRING = '\\N' THEN NULL ELSE VALUE:c32::INT END),
    arr_time STRING AS (VALUE:c41::STRING),
    arr_delay INT AS (CASE WHEN VALUE:c43::STRING = '\\N' THEN NULL ELSE VALUE:c43::INT END),
    cancelled INT AS (CASE WHEN VALUE:c48::STRING = '\\N' THEN NULL ELSE VALUE:c48::INT END),
    cancellation_code STRING AS (VALUE:c49::STRING),
    diverted INT AS (CASE WHEN VALUE:c50::STRING = '\\N' THEN NULL ELSE VALUE:c50::INT END),
    air_time INT AS (CASE WHEN VALUE:c51::STRING = '\\N' THEN NULL ELSE VALUE:c51::INT END),
    distance INT AS (CASE WHEN VALUE:c55::STRING = '\\N' THEN NULL ELSE VALUE:c55::INT END)
)
LOCATION=@RAW.CLASS_STAGE/ASG
AUTO_REFRESH = FALSE
FILE_FORMAT=(FORMAT_NAME='RAW.ONTIME_REPORTING_CSV_V2');

ALTER EXTERNAL TABLE CONFORMED.EXTERNAL_ONTIME_REPORTING_NO_PART REFRESH;

SELECT COUNT(*) as total_records
FROM CONFORMED.EXTERNAL_ONTIME_REPORTING_NO_PART;

-- STEP 9: Test Query WITHOUT Partitions
SELECT 
    year, quarter, month, origin, dest, op_carrier,
    AVG(arr_delay) as avg_arrival_delay,
    COUNT(*) as flight_count,
    SUM(CASE WHEN arr_delay > 0 THEN 1 ELSE 0 END) as delayed_count
FROM CONFORMED.EXTERNAL_ONTIME_REPORTING_NO_PART
WHERE year=2019 AND quarter=3 AND month=7 AND cancelled=0 AND origin='SEA'
GROUP BY year, quarter, month, origin, dest, op_carrier
ORDER BY avg_arrival_delay DESC
LIMIT 20;

-- STEP 10: Create External Table WITH Partitions


USE SCHEMA CONFORMED;

-- Step 1: Check file paths
LIST @RAW.CLASS_STAGE/ASG/2019/Q3/M7/;

-- Step 2: Test metadata extraction
SELECT 
    METADATA$FILENAME as file_path,
    SPLIT_PART(METADATA$FILENAME,'/',1) as part1,
    SPLIT_PART(METADATA$FILENAME,'/',2) as part2_year,
    SPLIT_PART(METADATA$FILENAME,'/',3) as part3_quarter,
    SPLIT_PART(METADATA$FILENAME,'/',4) as part4_month,
    $1 as year_from_data,
    $15 as origin
FROM @RAW.CLASS_STAGE/ASG/2019/Q3/M7/
(FILE_FORMAT => 'RAW.ONTIME_REPORTING_CSV_V2')
LIMIT 5;
-- Check if table exists
SHOW EXTERNAL TABLES IN SCHEMA CONFORMED;



-- Step 3: Drop and recreate with corrected partition logic
DROP EXTERNAL TABLE IF EXISTS CONFORMED.EXTERNAL_ONTIME_REPORTING;

CREATE EXTERNAL TABLE CONFORMED.EXTERNAL_ONTIME_REPORTING
(
    year INT AS (SPLIT_PART(METADATA$FILENAME,'/',3)::INT),
    quarter INT AS (SUBSTRING(SPLIT_PART(METADATA$FILENAME,'/',4),2,1)::INT),
    month INT AS (SUBSTRING(SPLIT_PART(METADATA$FILENAME,'/',5),2)::INT),
    day_of_month INT AS (CASE WHEN VALUE:c4::STRING = '\\N' THEN NULL ELSE VALUE:c4::INT END),
    day_of_week INT AS (CASE WHEN VALUE:c5::STRING = '\\N' THEN NULL ELSE VALUE:c5::INT END),
    fl_date DATE AS (CASE WHEN VALUE:c6::STRING = '\\N' THEN NULL ELSE VALUE:c6::DATE END),
    op_carrier STRING AS (VALUE:c9::STRING),
    tail_num STRING AS (VALUE:c11::STRING),
    origin STRING AS (VALUE:c15::STRING),
    origin_city_name STRING AS (VALUE:c16::STRING),
    origin_state_abr STRING AS (VALUE:c17::STRING),
    dest STRING AS (VALUE:c24::STRING),
    dest_city_name STRING AS (VALUE:c25::STRING),
    dest_state_abr STRING AS (VALUE:c26::STRING),
    dep_time STRING AS (VALUE:c31::STRING),
    dep_delay INT AS (CASE WHEN VALUE:c32::STRING = '\\N' THEN NULL ELSE VALUE:c32::INT END),
    arr_time STRING AS (VALUE:c41::STRING),
    arr_delay INT AS (CASE WHEN VALUE:c43::STRING = '\\N' THEN NULL ELSE VALUE:c43::INT END),
    cancelled INT AS (CASE WHEN VALUE:c48::STRING = '\\N' THEN NULL ELSE VALUE:c48::INT END),
    cancellation_code STRING AS (VALUE:c49::STRING),
    diverted INT AS (CASE WHEN VALUE:c50::STRING = '\\N' THEN NULL ELSE VALUE:c50::INT END),
    air_time INT AS (CASE WHEN VALUE:c51::STRING = '\\N' THEN NULL ELSE VALUE:c51::INT END),
    distance INT AS (CASE WHEN VALUE:c55::STRING = '\\N' THEN NULL ELSE VALUE:c55::INT END)
)
PARTITION BY (year, quarter, month)
LOCATION=@RAW.CLASS_STAGE/ASG
AUTO_REFRESH = FALSE
FILE_FORMAT=(FORMAT_NAME='RAW.ONTIME_REPORTING_CSV_V2');

ALTER EXTERNAL TABLE CONFORMED.EXTERNAL_ONTIME_REPORTING REFRESH;

SELECT year, quarter, month, COUNT(*) as record_count
FROM CONFORMED.EXTERNAL_ONTIME_REPORTING
GROUP BY year, quarter, month
ORDER BY year, quarter, month;

-- STEP 11: Test Query WITH Partitions
SELECT 
    year, quarter, month, origin, dest, op_carrier,
    AVG(arr_delay) as avg_arrival_delay,
    COUNT(*) as flight_count,
    SUM(CASE WHEN arr_delay > 0 THEN 1 ELSE 0 END) as delayed_count
FROM CONFORMED.EXTERNAL_ONTIME_REPORTING
WHERE year=2019 AND quarter=3 AND month=7 AND cancelled=0 AND origin='SEA'
GROUP BY year, quarter, month, origin, dest, op_carrier
ORDER BY avg_arrival_delay DESC
LIMIT 20;

-- STEP 12: Create Regular View
CREATE OR REPLACE VIEW CONFORMED.VW_ONTIME_SEA_ROUTES AS
SELECT year, quarter, month, fl_date, day_of_month, day_of_week,
       op_carrier, tail_num, origin, origin_city_name, dest, dest_city_name,
       dep_time, dep_delay, arr_time, arr_delay, air_time, distance
FROM CONFORMED.EXTERNAL_ONTIME_REPORTING
WHERE cancelled=0 AND origin='SEA';

SELECT year, month, dest, dest_city_name, AVG(arr_delay) as avg_arrival_delay, COUNT(*) as flight_count
FROM CONFORMED.VW_ONTIME_SEA_ROUTES
WHERE year=2019 AND quarter=3 AND month=7
GROUP BY year, month, dest, dest_city_name
ORDER BY flight_count DESC
LIMIT 10;

-- STEP 13: Create Materialized View
CREATE OR REPLACE MATERIALIZED VIEW CONFORMED.MV_ONTIME_ROUTE_PERFORMANCE AS
SELECT year, quarter, month, origin, origin_city_name, origin_state_abr,
       dest, dest_city_name, dest_state_abr, op_carrier,
       COUNT(*) as total_flights,
       SUM(CASE WHEN cancelled=0 THEN 1 ELSE 0 END) as completed_flights,
       SUM(CASE WHEN cancelled=1 THEN 1 ELSE 0 END) as cancelled_flights,
       SUM(CASE WHEN arr_delay>0 AND cancelled=0 THEN 1 ELSE 0 END) as delayed_flights,
       AVG(CASE WHEN cancelled=0 THEN arr_delay END) as avg_arrival_delay,
       MIN(CASE WHEN cancelled=0 THEN arr_delay END) as min_arrival_delay,
       MAX(CASE WHEN cancelled=0 THEN arr_delay END) as max_arrival_delay,
       AVG(CASE WHEN cancelled=0 THEN dep_delay END) as avg_departure_delay,
       AVG(CASE WHEN cancelled=0 THEN air_time END) as avg_air_time,
       AVG(distance) as avg_distance
FROM CONFORMED.EXTERNAL_ONTIME_REPORTING
GROUP BY year, quarter, month, origin, origin_city_name, origin_state_abr,
         dest, dest_city_name, dest_state_abr, op_carrier;

SELECT year, month, dest, dest_city_name, op_carrier, avg_arrival_delay, total_flights, delayed_flights
FROM CONFORMED.MV_ONTIME_ROUTE_PERFORMANCE
WHERE year=2019 AND quarter=3 AND month=7 AND origin='SEA'
ORDER BY total_flights DESC
LIMIT 10;

-- STEP 14: Performance Comparison Queries
-- Regular View
SELECT dest_city_name, op_carrier, AVG(arr_delay) as avg_delay, COUNT(*) as flights
FROM CONFORMED.VW_ONTIME_SEA_ROUTES
WHERE year=2019 AND quarter=3 AND month=7
GROUP BY dest_city_name, op_carrier
HAVING COUNT(*) >= 5
ORDER BY avg_delay DESC
LIMIT 10;

-- Materialized View
SELECT dest_city_name, op_carrier, avg_arrival_delay as avg_delay, total_flights as flights
FROM CONFORMED.MV_ONTIME_ROUTE_PERFORMANCE
WHERE year=2019 AND quarter=3 AND month=7 AND origin='SEA' AND total_flights>=5
ORDER BY avg_arrival_delay DESC
LIMIT 10;

-- STEP 15: Cleanup / Documentation
COMMENT ON TABLE CONFORMED.EXTERNAL_ONTIME_REPORTING IS 
'Assignment Part B Q1: External table with Year/Quarter/Month partitioning. Q3 data (July-Sept) for 2018-2021. Location: CLASS_STAGE/ASG/';

COMMENT ON VIEW CONFORMED.VW_ONTIME_SEA_ROUTES IS 
'View filtering cancelled flights for Seattle (SEA) routes.';

COMMENT ON MATERIALIZED VIEW CONFORMED.MV_ONTIME_ROUTE_PERFORMANCE IS 
'Pre-aggregated route performance metrics for fast analytical queries.';

ALTER SESSION UNSET QUERY_TAG;
ALTER WAREHOUSE CHEETAH_WH SUSPEND;