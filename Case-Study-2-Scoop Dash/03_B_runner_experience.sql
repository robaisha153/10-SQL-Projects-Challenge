-- 03_B_runner_experience.sql
-- Scoop Dash: Section B - Runner and Customer Experience
-- This file is self-contained: run the cleaning block first, then each query one at a time.

---------------------------------------------------------------
-- CLEANING BLOCK (run this first, in the same tab)
---------------------------------------------------------------
DROP TABLE IF EXISTS customer_orders_temp;
DROP TABLE IF EXISTS runner_orders_temp;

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
-- B1. How many runners signed up for each 1-week period? (week 1 starts 2023-01-01)
-- Expected: week 1 = 2, week 2 = 1, week 3 = 1
---------------------------------------------------------------
SELECT
  (registration_date - DATE '2023-01-01') / 7 + 1 AS registration_week,
  COUNT(*) AS runner_signups
FROM scoop_dash.runners
GROUP BY 1
ORDER BY 1;

---------------------------------------------------------------
-- B2. Average time (minutes) for each runner to arrive at the shop for pickup
-- Expected: runner 1 = 14.5, runner 2 = 19.0, runner 3 = 17.0
---------------------------------------------------------------
WITH pickup_cte AS (
  SELECT c.order_id, r.runner_id, c.order_time, r.pickup_time
  FROM customer_orders_temp AS c
  JOIN runner_orders_temp AS r
    ON c.order_id = r.order_id
  WHERE r.cancellation IS NULL
  GROUP BY c.order_id, r.runner_id, c.order_time, r.pickup_time
)
SELECT
  runner_id,
  ROUND(AVG(EXTRACT(EPOCH FROM (pickup_time - order_time)) / 60)::NUMERIC, 1) AS avg_pickup_minutes
FROM pickup_cte
GROUP BY runner_id
ORDER BY runner_id;

---------------------------------------------------------------
-- B3. Relationship between number of desserts and prep time
-- Expected: 1 dessert = 14.6 min, 2 desserts = 19.7 min
---------------------------------------------------------------
WITH prep_cte AS (
  SELECT
    c.order_id,
    COUNT(*) AS dessert_count,
    EXTRACT(EPOCH FROM (r.pickup_time - c.order_time)) / 60 AS prep_minutes
  FROM customer_orders_temp AS c
  JOIN runner_orders_temp AS r
    ON c.order_id = r.order_id
  WHERE r.cancellation IS NULL
  GROUP BY c.order_id, r.pickup_time, c.order_time
)
SELECT
  dessert_count,
  ROUND(AVG(prep_minutes)::NUMERIC, 1) AS avg_prep_minutes
FROM prep_cte
GROUP BY dessert_count
ORDER BY dessert_count;

---------------------------------------------------------------
-- B4. Average distance travelled for each customer
-- Expected: 201 = 10.00, 202 = 16.95, 203 = 14.50, 204 = 13.40, 206 = 25.00
---------------------------------------------------------------
WITH order_cte AS (
  SELECT DISTINCT c.order_id, c.customer_id, r.distance
  FROM customer_orders_temp AS c
  JOIN runner_orders_temp AS r
    ON c.order_id = r.order_id
  WHERE r.cancellation IS NULL
)
SELECT
  customer_id,
  ROUND(AVG(distance)::NUMERIC, 2) AS avg_distance_km
FROM order_cte
GROUP BY customer_id
ORDER BY customer_id;

---------------------------------------------------------------
-- B5. Difference between the longest and shortest delivery times
-- Expected: 25 minutes (40 - 15)
---------------------------------------------------------------
SELECT MAX(duration) - MIN(duration) AS delivery_time_difference
FROM runner_orders_temp;

---------------------------------------------------------------
-- B6. Average speed (km/h) for each runner for each delivery
-- Expected: order 1 = 30, 2 = 30, 3 = 34.29, 4 = 29.78, 5 = 32, 7 = 50, 8 = 35.1, 10 = 30
---------------------------------------------------------------
SELECT
  runner_id,
  order_id,
  distance,
  duration,
  ROUND((distance / duration * 60)::NUMERIC, 2) AS avg_speed_kmh
FROM runner_orders_temp
WHERE cancellation IS NULL
ORDER BY order_id;

---------------------------------------------------------------
-- B7. Successful delivery percentage for each runner
-- Expected: runner 1 = 100, runner 2 = 100, runner 3 = 50, runner 4 = 0
---------------------------------------------------------------
SELECT
  runner_id,
  COUNT(*) AS total_orders,
  COUNT(*) FILTER (WHERE cancellation IS NULL) AS delivered_orders,
  ROUND(100.0 * COUNT(*) FILTER (WHERE cancellation IS NULL) / COUNT(*), 2) AS success_pct
FROM runner_orders_temp
GROUP BY runner_id
ORDER BY runner_id;

---------------------------------------------------------------
-- B8a. Melt risk: delivered orders that took more than 30 minutes
-- Expected: orders 3 and 8, both runner 2
---------------------------------------------------------------
SELECT
  runner_id,
  order_id,
  duration
FROM runner_orders_temp
WHERE cancellation IS NULL
  AND duration > 30
ORDER BY order_id;

---------------------------------------------------------------
-- B8b. Share of each runner's deliveries that took more than 30 minutes
-- Expected: runner 1 = 0, runner 2 = 66.67, runner 3 = 0
---------------------------------------------------------------
SELECT
  runner_id,
  COUNT(*) AS delivered_orders,
  COUNT(*) FILTER (WHERE duration > 30) AS long_deliveries,
  ROUND(100.0 * COUNT(*) FILTER (WHERE duration > 30) / COUNT(*), 2) AS pct_long
FROM runner_orders_temp
WHERE cancellation IS NULL
GROUP BY runner_id
ORDER BY runner_id;
