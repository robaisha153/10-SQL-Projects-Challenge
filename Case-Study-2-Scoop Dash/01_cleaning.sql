-- 01_cleaning.sql
-- Scoop Dash: data cleaning
-- Temp tables only live for the current session (the current query tab).
-- If you close the tab or reconnect, run this file again.

DROP TABLE IF EXISTS customer_orders_temp;
DROP TABLE IF EXISTS runner_orders_temp;

---------------------------------------------------------------
-- 1) customer_orders_temp
--    - blank strings and the text 'null' become real NULLs
--    - row_id gives every dessert a unique number
---------------------------------------------------------------
CREATE TEMP TABLE customer_orders_temp AS
SELECT
  ROW_NUMBER() OVER (ORDER BY order_id, dessert_id) AS row_id,
  order_id,
  customer_id,
  dessert_id,
  NULLIF(NULLIF(TRIM(exclusions), ''), 'null') AS exclusions,
  NULLIF(NULLIF(TRIM(extras), ''), 'null')     AS extras,
  order_time
FROM scoop_dash.customer_orders;

---------------------------------------------------------------
-- 2) runner_orders_temp
--    - 'null' text and blanks become real NULLs
--    - units (km, mins, minute, minutes) are stripped from distance and duration
--    - columns are cast to proper data types
---------------------------------------------------------------
CREATE TEMP TABLE runner_orders_temp AS
SELECT
  order_id,
  runner_id,
  NULLIF(pickup_time, 'null')::TIMESTAMP AS pickup_time,
  NULLIF(REGEXP_REPLACE(distance, '[^0-9.]', '', 'g'), '')::FLOAT AS distance,
  NULLIF(REGEXP_REPLACE(duration, '[^0-9.]', '', 'g'), '')::INT   AS duration,
  NULLIF(NULLIF(TRIM(cancellation), ''), 'null') AS cancellation
FROM scoop_dash.runner_orders;

---------------------------------------------------------------
-- 3) Checks
---------------------------------------------------------------
-- Expected: 13 rows, exclusions and extras are real NULLs or real values
SELECT * FROM customer_orders_temp;

-- Expected: 10 rows, orders 6 and 9 have NULL pickup_time, distance and duration
SELECT * FROM runner_orders_temp;

-- Expected: pickup_time = timestamp, distance = double precision, duration = integer
SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'runner_orders_temp'
ORDER BY ordinal_position;

-- Expected: 0 (no leftover 'null' text or blanks)
SELECT COUNT(*) AS leftover_text_nulls
FROM runner_orders_temp
WHERE cancellation = 'null' OR cancellation = '';
