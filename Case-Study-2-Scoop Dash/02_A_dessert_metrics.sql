
-- =====================================================
-- PROJECT: SCOOP DASH
-- FILE: 02_A_dessert_metrics.sql
-- SECTION A: Dessert Metrics
-- =====================================================


-- A1. How many desserts were ordered?

SELECT
    COUNT(*) AS dessert_order_count
FROM scoop_dash.customer_orders_temp;


-- A2. How many unique customer orders were made?

SELECT
    COUNT(DISTINCT order_id) AS unique_order_count
FROM scoop_dash.customer_orders_temp;


-- A3. How many successful orders were delivered by each runner?

SELECT
    runner_id,
    COUNT(*) AS successful_orders
FROM scoop_dash.runner_orders_temp
WHERE cancellation IS NULL
GROUP BY runner_id
ORDER BY runner_id;


-- A4. How many of each type of dessert was delivered?

SELECT
    d.dessert_name,
    COUNT(*) AS delivered_dessert_count
FROM scoop_dash.customer_orders_temp AS c
JOIN scoop_dash.runner_orders_temp AS r
    ON c.order_id = r.order_id
JOIN scoop_dash.dessert_names AS d
    ON c.dessert_id = d.dessert_id
WHERE r.cancellation IS NULL
GROUP BY d.dessert_name
ORDER BY delivered_dessert_count DESC;


-- A5. Desserts ordered by each customer

SELECT
    c.customer_id,
    d.dessert_name,
    COUNT(*) AS order_count
FROM scoop_dash.customer_orders_temp AS c
JOIN scoop_dash.dessert_names AS d
    ON c.dessert_id = d.dessert_id
GROUP BY
    c.customer_id,
    d.dessert_name
ORDER BY
    c.customer_id,
    d.dessert_name;


-- A6. Maximum desserts delivered in a single order

WITH dessert_count_cte AS (
    SELECT
        c.order_id,
        COUNT(*) AS desserts_per_order
    FROM scoop_dash.customer_orders_temp AS c
    JOIN scoop_dash.runner_orders_temp AS r
        ON c.order_id = r.order_id
    WHERE r.cancellation IS NULL
    GROUP BY c.order_id
)

SELECT
    MAX(desserts_per_order) AS max_desserts
FROM dessert_count_cte;


-- =====================================================
-- END OF SECTION A
-- =====================================================
