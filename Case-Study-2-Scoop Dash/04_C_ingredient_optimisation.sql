-- 04_C_ingredient_optimisation.sql
-- Scoop Dash: Section C - Ingredient Optimisation
-- Self-contained: run the cleaning block and the helper tables first (same tab),
-- then run each question one at a time.

---------------------------------------------------------------
-- CLEANING BLOCK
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
-- HELPER TABLES (split the comma-separated text into one row per ingredient)
-- A NULL exclusions/extras value simply produces no rows.
---------------------------------------------------------------
DROP TABLE IF EXISTS recipe_long;
DROP TABLE IF EXISTS exclusions_long;
DROP TABLE IF EXISTS extras_long;

CREATE TEMP TABLE recipe_long AS
SELECT r.dessert_id, t.id_text::INT AS ingredient_id
FROM scoop_dash.dessert_recipes AS r
CROSS JOIN LATERAL REGEXP_SPLIT_TO_TABLE(r.ingredients, ',\s*') AS t(id_text);

CREATE TEMP TABLE exclusions_long AS
SELECT c.row_id, c.order_id, t.id_text::INT AS ingredient_id
FROM customer_orders_temp AS c
CROSS JOIN LATERAL REGEXP_SPLIT_TO_TABLE(c.exclusions, ',\s*') AS t(id_text);

CREATE TEMP TABLE extras_long AS
SELECT c.row_id, c.order_id, t.id_text::INT AS ingredient_id
FROM customer_orders_temp AS c
CROSS JOIN LATERAL REGEXP_SPLIT_TO_TABLE(c.extras, ',\s*') AS t(id_text);

---------------------------------------------------------------
-- C1. What are the standard ingredients for each dessert?
-- Expected: Choco Crunch Sundae = Vanilla Ice Cream, Chocolate Ice Cream, Whipped Cream,
--           Chocolate Sauce, Sprinkles, Crushed Nuts, Cherry, Caramel Drizzle
--           Berry Swirl Cup = Vanilla Ice Cream, Strawberry Ice Cream, Whipped Cream,
--           Sprinkles, Cherry, Fresh Berries
---------------------------------------------------------------
SELECT
  d.dessert_name,
  STRING_AGG(i.ingredient_name, ', ' ORDER BY i.ingredient_id) AS standard_ingredients
FROM recipe_long AS rl
JOIN scoop_dash.dessert_names AS d
  ON rl.dessert_id = d.dessert_id
JOIN scoop_dash.dessert_ingredients AS i
  ON rl.ingredient_id = i.ingredient_id
GROUP BY d.dessert_name
ORDER BY d.dessert_name;

---------------------------------------------------------------
-- C2. What was the most commonly added extra?
-- Expected: Caramel Drizzle = 3 (then Chocolate Sauce = 2)
---------------------------------------------------------------
SELECT
  i.ingredient_name,
  COUNT(*) AS times_added
FROM extras_long AS e
JOIN scoop_dash.dessert_ingredients AS i
  ON e.ingredient_id = i.ingredient_id
GROUP BY i.ingredient_name
ORDER BY times_added DESC, i.ingredient_name;

---------------------------------------------------------------
-- C3. What was the most common exclusion?
-- Expected: Crushed Nuts = 3 (then Whipped Cream = 1, Sprinkles = 1)
---------------------------------------------------------------
SELECT
  i.ingredient_name,
  COUNT(*) AS times_excluded
FROM exclusions_long AS e
JOIN scoop_dash.dessert_ingredients AS i
  ON e.ingredient_id = i.ingredient_id
GROUP BY i.ingredient_name
ORDER BY times_excluded DESC, i.ingredient_name;

---------------------------------------------------------------
-- C4. Generate an order item for each record in customer_orders
-- Expected (13 rows), for example:
--   Choco Crunch Sundae
--   Choco Crunch Sundae - Exclude Crushed Nuts
--   Berry Swirl Cup - Extra Chocolate Sauce
--   Choco Crunch Sundae - Exclude Whipped Cream - Extra Cherry, Caramel Drizzle
--   Choco Crunch Sundae - Exclude Sprinkles, Crushed Nuts - Extra Whipped Cream
-- (The two order-4 rows may appear in either order.)
---------------------------------------------------------------
WITH excl_cte AS (
  SELECT e.row_id,
         STRING_AGG(i.ingredient_name, ', ' ORDER BY i.ingredient_id) AS excl_list
  FROM exclusions_long AS e
  JOIN scoop_dash.dessert_ingredients AS i
    ON e.ingredient_id = i.ingredient_id
  GROUP BY e.row_id
),
extra_cte AS (
  SELECT x.row_id,
         STRING_AGG(i.ingredient_name, ', ' ORDER BY i.ingredient_id) AS extra_list
  FROM extras_long AS x
  JOIN scoop_dash.dessert_ingredients AS i
    ON x.ingredient_id = i.ingredient_id
  GROUP BY x.row_id
)
SELECT
  c.row_id,
  c.order_id,
  d.dessert_name
    || COALESCE(' - Exclude ' || e.excl_list, '')
    || COALESCE(' - Extra '   || x.extra_list, '') AS order_item
FROM customer_orders_temp AS c
JOIN scoop_dash.dessert_names AS d
  ON c.dessert_id = d.dessert_id
LEFT JOIN excl_cte AS e ON c.row_id = e.row_id
LEFT JOIN extra_cte AS x ON c.row_id = x.row_id
ORDER BY c.row_id;

---------------------------------------------------------------
-- C5. Alphabetical ingredient list per order, with 2x for doubled ingredients
-- Logic: recipe ingredients, minus exclusions, plus extras (an extra of an
-- ingredient already in the recipe makes it 2x).
-- Expected, for example:
--   Choco Crunch Sundae: Caramel Drizzle, Cherry, Chocolate Ice Cream, Chocolate Sauce,
--     Crushed Nuts, Sprinkles, Vanilla Ice Cream, Whipped Cream
--   Choco Crunch Sundae: 2xCaramel Drizzle, 2xCherry, Chocolate Ice Cream, Chocolate Sauce,
--     Crushed Nuts, Sprinkles, Vanilla Ice Cream      (excluded Whipped Cream)
--   Berry Swirl Cup: Cherry, Chocolate Sauce, Fresh Berries, Sprinkles,
--     Strawberry Ice Cream, Vanilla Ice Cream, Whipped Cream   (extra Chocolate Sauce)
---------------------------------------------------------------
WITH combined AS (
  SELECT c.row_id, rl.ingredient_id
  FROM customer_orders_temp AS c
  JOIN recipe_long AS rl
    ON c.dessert_id = rl.dessert_id
  WHERE NOT EXISTS (
    SELECT 1
    FROM exclusions_long AS e
    WHERE e.row_id = c.row_id
      AND e.ingredient_id = rl.ingredient_id
  )
  UNION ALL
  SELECT row_id, ingredient_id
  FROM extras_long
),
counted AS (
  SELECT cb.row_id, i.ingredient_name, COUNT(*) AS qty
  FROM combined AS cb
  JOIN scoop_dash.dessert_ingredients AS i
    ON cb.ingredient_id = i.ingredient_id
  GROUP BY cb.row_id, i.ingredient_name
)
SELECT
  c.row_id,
  c.order_id,
  d.dessert_name || ': ' ||
  STRING_AGG(
    CASE WHEN ct.qty > 1 THEN ct.qty::TEXT || 'x' ELSE '' END || ct.ingredient_name,
    ', ' ORDER BY ct.ingredient_name
  ) AS ingredient_list
FROM counted AS ct
JOIN customer_orders_temp AS c
  ON ct.row_id = c.row_id
JOIN scoop_dash.dessert_names AS d
  ON c.dessert_id = d.dessert_id
GROUP BY c.row_id, c.order_id, d.dessert_name
ORDER BY c.row_id;

---------------------------------------------------------------
-- C6. Total quantity of each ingredient used in all DELIVERED desserts
-- Expected: Cherry 12, Vanilla Ice Cream 11, Whipped Cream 11, Caramel Drizzle 10,
--           Sprinkles 10, Chocolate Sauce 9, Chocolate Ice Cream 8, Crushed Nuts 5,
--           Fresh Berries 4, Strawberry Ice Cream 3   (total 83)
---------------------------------------------------------------
WITH combined AS (
  SELECT c.row_id, rl.ingredient_id
  FROM customer_orders_temp AS c
  JOIN recipe_long AS rl
    ON c.dessert_id = rl.dessert_id
  WHERE NOT EXISTS (
    SELECT 1
    FROM exclusions_long AS e
    WHERE e.row_id = c.row_id
      AND e.ingredient_id = rl.ingredient_id
  )
  UNION ALL
  SELECT row_id, ingredient_id
  FROM extras_long
)
SELECT
  i.ingredient_name,
  COUNT(*) AS total_quantity
FROM combined AS cb
JOIN customer_orders_temp AS c
  ON cb.row_id = c.row_id
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
 AND r.cancellation IS NULL
JOIN scoop_dash.dessert_ingredients AS i
  ON cb.ingredient_id = i.ingredient_id
GROUP BY i.ingredient_name
ORDER BY total_quantity DESC, i.ingredient_name;

---------------------------------------------------------------
-- C7. Allergy check: which customers excluded Crushed Nuts, and how many of
--     those nut-free desserts were actually delivered?
-- Expected: customers 203, 204 and 206, each with 1 nut-free dessert ordered
--           and 1 delivered
---------------------------------------------------------------
SELECT
  c.customer_id,
  COUNT(*) AS nut_free_desserts_ordered,
  COUNT(*) FILTER (WHERE r.cancellation IS NULL) AS nut_free_desserts_delivered
FROM exclusions_long AS e
JOIN customer_orders_temp AS c
  ON e.row_id = c.row_id
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
WHERE e.ingredient_id = 7
GROUP BY c.customer_id
ORDER BY c.customer_id;
