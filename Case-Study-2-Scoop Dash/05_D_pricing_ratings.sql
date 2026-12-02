-- 05_D_pricing_ratings.sql
-- Scoop Dash: Section D - Pricing and Ratings
-- Self-contained: run the cleaning block and the price table first (same tab),
-- then run each question one at a time.

---------------------------------------------------------------
-- CLEANING BLOCK
---------------------------------------------------------------
DROP TABLE IF EXISTS customer_orders_temp;
DROP TABLE IF EXISTS runner_orders_temp;
DROP TABLE IF EXISTS dessert_prices;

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

-- Menu prices: Choco Crunch Sundae = $8, Berry Swirl Cup = $7
CREATE TEMP TABLE dessert_prices AS
SELECT * FROM (VALUES (1, 8), (2, 7)) AS p(dessert_id, price);

---------------------------------------------------------------
-- D1. Money made so far: delivered desserts only, no charge for changes, no delivery fee
-- Expected: 85  (8 x $8 + 3 x $7)
---------------------------------------------------------------
SELECT SUM(p.price) AS total_revenue
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
JOIN dessert_prices AS p
  ON c.dessert_id = p.dessert_id
WHERE r.cancellation IS NULL;

---------------------------------------------------------------
-- D2. Same, plus $1 for every extra topping
-- Expected: 91  (85 + 6 extra toppings on delivered desserts)
---------------------------------------------------------------
SELECT
  SUM(p.price) AS base_revenue,
  SUM(COALESCE(ARRAY_LENGTH(STRING_TO_ARRAY(c.extras, ','), 1), 0)) AS extra_charges,
  SUM(p.price)
    + SUM(COALESCE(ARRAY_LENGTH(STRING_TO_ARRAY(c.extras, ','), 1), 0)) AS total_revenue
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
JOIN dessert_prices AS p
  ON c.dessert_id = p.dessert_id
WHERE r.cancellation IS NULL;

---------------------------------------------------------------
-- D3. First extra on a dessert is free, each additional extra costs $1
-- Expected: 86  (85 + $1: only order 4's first dessert has 2 extras)
---------------------------------------------------------------
SELECT
  SUM(p.price) AS base_revenue,
  SUM(GREATEST(COALESCE(ARRAY_LENGTH(STRING_TO_ARRAY(c.extras, ','), 1), 0) - 1, 0)) AS extra_charges,
  SUM(p.price)
    + SUM(GREATEST(COALESCE(ARRAY_LENGTH(STRING_TO_ARRAY(c.extras, ','), 1), 0) - 1, 0)) AS total_revenue
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
JOIN dessert_prices AS p
  ON c.dessert_id = p.dessert_id
WHERE r.cancellation IS NULL;

---------------------------------------------------------------
-- D4. Ratings table: schema + my own 1-5 ratings for each successful order
-- (a real table inside scoop_dash, so it survives closing the tab)
-- Expected: 8 rows, one per delivered order (1, 2, 3, 4, 5, 7, 8, 10)
---------------------------------------------------------------
DROP TABLE IF EXISTS scoop_dash.runner_ratings;

CREATE TABLE scoop_dash.runner_ratings (
  order_id INTEGER PRIMARY KEY,
  rating   INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5)
);

INSERT INTO scoop_dash.runner_ratings (order_id, rating) VALUES
  (1, 5),
  (2, 4),
  (3, 3),   -- 35-minute delivery
  (4, 4),
  (5, 5),
  (7, 3),
  (8, 2),   -- 40-minute delivery, the longest
  (10, 5);

SELECT * FROM scoop_dash.runner_ratings ORDER BY order_id;

---------------------------------------------------------------
-- D5. One table for successful deliveries
-- Expected (8 rows):
--  order | customer | runner | rating | pickup_min | duration | speed | desserts
--    1   |   201    |   1    |   5    |    13      |   24     | 30.0  |   1
--    2   |   202    |   1    |   4    |    15      |   21     | 30.0  |   1
--    3   |   203    |   2    |   3    |    20      |   35     | 34.3  |   2
--    4   |   204    |   3    |   4    |    17      |   27     | 29.8  |   2
--    5   |   201    |   2    |   5    |    15      |   15     | 32.0  |   1
--    7   |   206    |   1    |   3    |    20      |   30     | 50.0  |   1
--    8   |   202    |   2    |   2    |    22      |   40     | 35.1  |   2
--   10   |   203    |   1    |   5    |    10      |   18     | 30.0  |   1
---------------------------------------------------------------
SELECT
  c.customer_id,
  c.order_id,
  r.runner_id,
  rr.rating,
  c.order_time,
  r.pickup_time,
  ROUND(EXTRACT(EPOCH FROM (r.pickup_time - c.order_time)) / 60)::INT AS minutes_to_pickup,
  r.duration AS delivery_duration_min,
  ROUND((r.distance / r.duration * 60)::NUMERIC, 1) AS avg_speed_kmh,
  COUNT(*) AS total_desserts
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
JOIN scoop_dash.runner_ratings AS rr
  ON c.order_id = rr.order_id
WHERE r.cancellation IS NULL
GROUP BY
  c.customer_id, c.order_id, r.runner_id, rr.rating,
  c.order_time, r.pickup_time, r.duration, r.distance
ORDER BY c.order_id;

---------------------------------------------------------------
-- D6. Money left after paying runners $0.35 per km
-- (fixed prices, no cost for extras, delivered orders only)
-- Expected: revenue 85.00, runner pay about 42.46 (121.3 km x 0.35),
--           money left about 42.55
---------------------------------------------------------------
WITH revenue_cte AS (
  SELECT SUM(p.price) AS revenue
  FROM customer_orders_temp AS c
  JOIN runner_orders_temp AS r
    ON c.order_id = r.order_id
  JOIN dessert_prices AS p
    ON c.dessert_id = p.dessert_id
  WHERE r.cancellation IS NULL
),
cost_cte AS (
  SELECT SUM(distance)::NUMERIC * 0.35 AS runner_pay
  FROM runner_orders_temp
  WHERE cancellation IS NULL
)
SELECT
  rv.revenue,
  ROUND(cs.runner_pay, 2) AS runner_pay,
  ROUND(rv.revenue - cs.runner_pay, 2) AS money_left
FROM revenue_cte AS rv
CROSS JOIN cost_cte AS cs;
