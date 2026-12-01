[images.zip](https://github.com/user-attachments/files/35692824/images.zip)
![Scoop Dash banner](images/banner_pink.svg)

# 🍦 Case Study: Scoop Dash

*SQL practice project #2 of my 10 SQL projects series (PostgreSQL).*

> The structure of this case study is adapted from Danny Ma's [8 Week SQL Challenge](https://8weeksqlchallenge.com), Case Study #2: Pizza Runner. The Scoop Dash dataset, questions and solutions are my own adaptation.

## 📚 Table of Contents

- [Business Task](#business-task)
- [Entity Relationship Diagram](#entity-relationship-diagram)
- [Repository Files](#repository-files)
- [Data Cleaning and Transformation](#data-cleaning-and-transformation)
- [Solution](#solution)
  - [A. Dessert Metrics](#a-dessert-metrics)
  - [B. Runner and Customer Experience](#b-runner-and-customer-experience)
  - [C. Ingredient Optimisation](#c-ingredient-optimisation)
  - [D. Pricing and Ratings](#d-pricing-and-ratings)
- [Key Findings](#key-findings)
- [SQL Skills Demonstrated](#sql-skills-demonstrated)

## Business Task

Mia runs an ice cream shop and wants to deliver desserts through freelance "runners". She built a mobile app so customers can order and customise their dessert by removing or adding toppings. Because ice cream melts, delivery speed matters. Mia needs help answering questions about orders, runner performance, ingredient usage and revenue.

## Dataset and Entity Relationship Diagram

The dataset lives in the `scoop_dash` schema and is small (10 orders, 13 desserts, 4 runners, 10 ingredients). It is messy on purpose: blank strings, the text `'null'`, real NULLs, and distances and durations stored as text with units.

| Table | Description |
|---|---|
| `runners` | Runner IDs and registration dates |
| `customer_orders` | One row per dessert ordered, with exclusions and extras stored as comma-separated text |
| `runner_orders` | Pickup time, distance, duration and cancellation reason for each order |
| `dessert_names` | Menu: Choco Crunch Sundae ($8) and Berry Swirl Cup ($7) |
| `dessert_recipes` | Standard ingredient IDs for each dessert, stored as comma-separated text |
| `dessert_ingredients` | Ingredient ID to name lookup |

![Entity Relationship Diagram](images/erd.svg)
## Repository Files

| File | Contents |
|---|---|
| `scoop_dash_setup.sql` | Creates the schema and loads the dataset |
| `01_cleaning.sql` | Cleaning queries that build `customer_orders_temp` and `runner_orders_temp` |
| `02_A_dessert_metrics.sql` | A. Dessert Metrics |
| `03_B_runner_experience.sql` | B. Runner and Customer Experience |
| `04_C_ingredient_optimisation.sql` | C. Ingredient Optimisation |
| `05_D_pricing_ratings.sql` | D. Pricing and Ratings |
| `images/` | Screenshots of every query result |

**How to run:** run `scoop_dash_setup.sql` first. Every section file also contains its own cleaning block. Temp tables only live for the current session, so run the cleaning block first, in the same query tab.

## Data Cleaning and Transformation

### Table: `customer_orders`

Looking at the raw `customer_orders` table, there are problems in two columns:

- In the `exclusions` column there are blank strings `''`, the text `'null'` and real NULL values.
- In the `extras` column there are blank strings `''`, the text `'null'` and real NULL values.

![Raw customer_orders](images/raw_customer_orders.png)

Course of action:

- Create a temporary table with all the columns.
- Turn blanks and the text `'null'` into **real NULLs** in `exclusions` and `extras`.
- Add a `row_id` so every dessert has a unique number (needed in Section C).

```sql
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
```

This is how the clean `customer_orders_temp` table looks, and all queries below use it:

![Clean customer_orders_temp](images/clean_customer_orders.png)

### Table: `runner_orders`

Looking at the raw `runner_orders` table:

- `pickup_time`, `distance` and `duration` contain the text `'null'` for cancelled orders.
- `distance` and `duration` are text with units (`km`, `mins`, `minute`, `minutes`), and some rows have no unit at all.
- `cancellation` contains NULL, the text `'null'` and blank strings.

![Raw runner_orders](images/raw_runner_orders.png)

Course of action:

- Turn blanks and the text `'null'` into real NULLs.
- Strip everything except digits and the decimal point from `distance` and `duration` with `REGEXP_REPLACE`, which handles every unit variant at once.
- Cast `pickup_time`, `distance` and `duration` to `TIMESTAMP`, `FLOAT` and `INT`.

```sql
CREATE TEMP TABLE runner_orders_temp AS
SELECT
  order_id,
  runner_id,
  NULLIF(pickup_time, 'null')::TIMESTAMP AS pickup_time,
  NULLIF(REGEXP_REPLACE(distance, '[^0-9.]', '', 'g'), '')::FLOAT AS distance,
  NULLIF(REGEXP_REPLACE(duration, '[^0-9.]', '', 'g'), '')::INT   AS duration,
  NULLIF(NULLIF(TRIM(cancellation), ''), 'null') AS cancellation
FROM scoop_dash.runner_orders;
```

This is how the clean `runner_orders_temp` table looks, and all queries below use it:

![Clean runner_orders_temp](images/clean_runner_orders.png)

**Why real NULLs instead of `' '` or `0`?** `AVG`, `MIN`, `MAX` and `COUNT(column)` ignore NULLs, so cancelled orders do not distort the results. Replacing them with `0` would drag averages down and turn the shortest delivery into 0 minutes. It also means successful deliveries can be found with `cancellation IS NULL` instead of a `distance != 0` workaround.

## Solution

All queries below were run in PostgreSQL. Successful deliveries are orders where `cancellation IS NULL`.

### A. Dessert Metrics

#### A1. How many desserts were ordered?

```sql
SELECT COUNT(*) AS dessert_order_count
FROM customer_orders_temp;
```

**Answer:**

![A1 result](images/A1.png)

A total of **13 desserts** were ordered.

#### A2. How many unique customer orders were made?

```sql
SELECT COUNT(DISTINCT order_id) AS unique_order_count
FROM customer_orders_temp;
```

**Answer:**

![A2 result](images/A2.png)

There are **10 unique customer orders**.

#### A3. How many successful orders were delivered by each runner?

```sql
SELECT
  runner_id,
  COUNT(order_id) AS successful_orders
FROM runner_orders_temp
WHERE cancellation IS NULL
GROUP BY runner_id
ORDER BY runner_id;
```

**Answer:**

![A3 result](images/A3.png)

- Runner 1 delivered **4** orders.
- Runner 2 delivered **3** orders.
- Runner 3 delivered **1** order.
- Runner 4 has no deliveries, because their only order was cancelled by the shop.

#### A4. How many of each type of dessert was delivered?

```sql
SELECT
  d.dessert_name,
  COUNT(c.dessert_id) AS delivered_dessert_count
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
JOIN scoop_dash.dessert_names AS d
  ON c.dessert_id = d.dessert_id
WHERE r.cancellation IS NULL
GROUP BY d.dessert_name
ORDER BY delivered_dessert_count DESC;
```

**Answer:**

![A4 result](images/A4.png)

**8 Choco Crunch Sundaes** and **3 Berry Swirl Cups** were delivered (11 desserts in total).

#### A5. How many Choco Crunch Sundaes and Berry Swirl Cups were ordered by each customer?

```sql
SELECT
  c.customer_id,
  d.dessert_name,
  COUNT(*) AS order_count
FROM customer_orders_temp AS c
JOIN scoop_dash.dessert_names AS d
  ON c.dessert_id = d.dessert_id
GROUP BY c.customer_id, d.dessert_name
ORDER BY c.customer_id, d.dessert_name;
```

**Answer:**

![A5 result](images/A5.png)

- Customer 201 ordered 1 Choco Crunch Sundae and 1 Berry Swirl Cup.
- Customer 202 ordered 2 Choco Crunch Sundaes and 1 Berry Swirl Cup.
- Customer 203 ordered 2 Choco Crunch Sundaes and 1 Berry Swirl Cup.
- Customer 204 ordered 2 Choco Crunch Sundaes.
- Customer 205 ordered 1 Berry Swirl Cup.
- Customer 206 ordered 1 Choco Crunch Sundae.
- Customer 207 ordered 1 Choco Crunch Sundae.

#### A6. What was the maximum number of desserts delivered in a single order?

```sql
WITH dessert_count_cte AS (
  SELECT
    c.order_id,
    COUNT(c.dessert_id) AS desserts_per_order
  FROM customer_orders_temp AS c
  JOIN runner_orders_temp AS r
    ON c.order_id = r.order_id
  WHERE r.cancellation IS NULL
  GROUP BY c.order_id
)
SELECT MAX(desserts_per_order) AS max_desserts
FROM dessert_count_cte;
```

**Answer:**

![A6 result](images/A6.png)

The maximum number of desserts delivered in a single order is **2**.

#### A7. For each customer, how many delivered desserts had at least 1 change and how many had no changes?

```sql
SELECT
  c.customer_id,
  SUM(CASE WHEN c.exclusions IS NOT NULL OR c.extras IS NOT NULL THEN 1 ELSE 0 END) AS at_least_1_change,
  SUM(CASE WHEN c.exclusions IS NULL AND c.extras IS NULL THEN 1 ELSE 0 END)        AS no_change
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
WHERE r.cancellation IS NULL
GROUP BY c.customer_id
ORDER BY c.customer_id;
```

**Answer:**

![A7 result](images/A7.png)

- Customers 201, 202 and 203 had a mix of changed and unchanged desserts.
- Customers 204 and 206 customised **every** dessert that was delivered to them.

#### A8. How many delivered desserts had both exclusions and extras?

```sql
SELECT COUNT(*) AS dessert_count_with_both
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
WHERE r.cancellation IS NULL
  AND c.exclusions IS NOT NULL
  AND c.extras IS NOT NULL;
```

**Answer:**

![A8 result](images/A8.png)

**2** delivered desserts had both exclusions and extras (one in order 4 and one in order 7).

#### A9. What was the total volume of desserts ordered for each hour of the day?

```sql
SELECT
  EXTRACT(HOUR FROM order_time)::INT AS hour_of_day,
  COUNT(*) AS dessert_count
FROM customer_orders_temp
GROUP BY 1
ORDER BY 1;
```

**Answer:**

![A9 result](images/A9.png)

- The busiest hour is **18:00** with 3 desserts.
- 12:00, 13:00, 19:00 and 21:00 each had 2 desserts.
- 11:00 and 20:00 were the quietest hours with 1 dessert each.

#### A10. What was the volume of desserts ordered for each day of the week?

```sql
SELECT
  TO_CHAR(order_time, 'FMDay') AS day_of_week,
  COUNT(*) AS dessert_count
FROM customer_orders_temp
GROUP BY EXTRACT(ISODOW FROM order_time), TO_CHAR(order_time, 'FMDay')
ORDER BY EXTRACT(ISODOW FROM order_time);
```

**Answer:**

![A10 result](images/A10.png)

- **Wednesday** is the busiest day with 3 desserts.
- Monday, Thursday, Friday and Saturday had 2 desserts each.
- Tuesday and Sunday had 1 dessert each.

### B. Runner and Customer Experience

#### B1. How many runners signed up for each 1-week period? (week 1 starts 2023-01-01)

```sql
SELECT
  (registration_date - DATE '2023-01-01') / 7 + 1 AS registration_week,
  COUNT(*) AS runner_signups
FROM scoop_dash.runners
GROUP BY 1
ORDER BY 1;
```

**Answer:**

![B1 result](images/B1.png)

- In week 1 (starting 2023-01-01), **2** runners signed up.
- In weeks 2 and 3, **1** runner signed up each week.

#### B2. What was the average time in minutes it took for each runner to arrive at the shop to pick up the order?

```sql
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
```

**Answer:**

![B2 result](images/B2.png)

Runner 1 takes **14.5** minutes on average to arrive for pickup, Runner 2 takes **19.0** and Runner 3 takes **17.0**. Runner 4 has no delivered orders, so they do not appear.

#### B3. Is there any relationship between the number of desserts and how long the order takes to prepare?

```sql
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
```

**Answer:**

![B3 result](images/B3.png)

A 1-dessert order takes about **14.6** minutes to prepare and a 2-dessert order about **19.7** minutes. Bigger orders take longer in total (about 5 minutes more) but less time per dessert. This is based on only 8 delivered orders, so treat it as a small-sample observation.

#### B4. What was the average distance travelled for each customer?

```sql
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
```

**Answer:**

![B4 result](images/B4.png)

Customer 201 lives about 10 km away on average, customer 202 about 16.95 km, customer 203 about 14.5 km and customer 204 about 13.4 km. Customer 206 is the furthest at 25 km. Each order is counted once, even when it contains 2 desserts.

#### B5. What was the difference between the longest and shortest delivery times for all orders?

```sql
SELECT MAX(duration) - MIN(duration) AS delivery_time_difference
FROM runner_orders_temp;
```

**Answer:**

![B5 result](images/B5.png)

The difference between the longest (40 minutes) and shortest (15 minutes) delivery is **25 minutes**.

#### B6. What was the average speed for each runner for each delivery, and do you notice any trend?

```sql
SELECT
  runner_id,
  order_id,
  distance,
  duration,
  ROUND((distance / duration * 60)::NUMERIC, 2) AS avg_speed_kmh
FROM runner_orders_temp
WHERE cancellation IS NULL
ORDER BY order_id;
```

**Answer:**

![B6 result](images/B6.png)

- Runner 1's speeds range from 30 km/h to 50 km/h. Order 7 at 50 km/h is much faster than every other delivery and worth checking.
- Runner 2's speeds are consistent, between 32 and 35.1 km/h.
- Runner 3's only delivery was 29.78 km/h.
- Most deliveries sit around 30 km/h.

#### B7. What is the successful delivery percentage for each runner?

```sql
SELECT
  runner_id,
  COUNT(*) AS total_orders,
  COUNT(*) FILTER (WHERE cancellation IS NULL) AS delivered_orders,
  ROUND(100.0 * COUNT(*) FILTER (WHERE cancellation IS NULL) / COUNT(*), 2) AS success_pct
FROM runner_orders_temp
GROUP BY runner_id
ORDER BY runner_id;
```

**Answer:**

![B7 result](images/B7.png)

- Runner 1 and Runner 2 have **100%** successful deliveries.
- Runner 3 has **50%** and Runner 4 has **0%**.
- Both cancellations (order 6 by the customer, order 9 by the shop) were out of the runner's control, so these percentages are not a fair measure of runner performance.

#### B8a. Melt risk (part 1): which delivered orders took more than 30 minutes?

```sql
SELECT
  runner_id,
  order_id,
  duration
FROM runner_orders_temp
WHERE cancellation IS NULL
  AND duration > 30
ORDER BY order_id;
```

**Answer:**

![B8a result](images/B8a.png)

Orders 3 and 8 took more than 30 minutes (35 and 40 minutes). Both were delivered by Runner 2. Order 7 took exactly 30 minutes, so it is not included.

#### B8b. Melt risk (part 2): what share of each runner's deliveries took more than 30 minutes?

```sql
SELECT
  runner_id,
  COUNT(*) AS delivered_orders,
  COUNT(*) FILTER (WHERE duration > 30) AS long_deliveries,
  ROUND(100.0 * COUNT(*) FILTER (WHERE duration > 30) / COUNT(*), 2) AS pct_long
FROM runner_orders_temp
WHERE cancellation IS NULL
GROUP BY runner_id
ORDER BY runner_id;
```

**Answer:**

![B8b result](images/B8b.png)

2 of Runner 2's 3 deliveries (**66.67%**) took more than 30 minutes, which is a melt risk for ice cream. Runners 1 and 3 had none.

### C. Ingredient Optimisation

The exclusions, extras and recipes are stored as comma-separated text such as `'8, 9'`, so they cannot be joined directly. These helper tables split each value into one row per ingredient with `REGEXP_SPLIT_TO_TABLE`. A NULL value simply produces no rows.

```sql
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
```

#### C1. What are the standard ingredients for each dessert?

```sql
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
```

**Answer:**

![C1 result](images/C1.png)

- Choco Crunch Sundae: Vanilla Ice Cream, Chocolate Ice Cream, Whipped Cream, Chocolate Sauce, Sprinkles, Crushed Nuts, Cherry, Caramel Drizzle.
- Berry Swirl Cup: Vanilla Ice Cream, Strawberry Ice Cream, Whipped Cream, Sprinkles, Cherry, Fresh Berries.

#### C2. What was the most commonly added extra?

```sql
SELECT
  i.ingredient_name,
  COUNT(*) AS times_added
FROM extras_long AS e
JOIN scoop_dash.dessert_ingredients AS i
  ON e.ingredient_id = i.ingredient_id
GROUP BY i.ingredient_name
ORDER BY times_added DESC, i.ingredient_name;
```

**Answer:**

![C2 result](images/C2.png)

**Caramel Drizzle** is the most commonly added extra (3 times), followed by Chocolate Sauce (2 times). This counts all orders, including cancelled ones.

#### C3. What was the most common exclusion?

```sql
SELECT
  i.ingredient_name,
  COUNT(*) AS times_excluded
FROM exclusions_long AS e
JOIN scoop_dash.dessert_ingredients AS i
  ON e.ingredient_id = i.ingredient_id
GROUP BY i.ingredient_name
ORDER BY times_excluded DESC, i.ingredient_name;
```

**Answer:**

![C3 result](images/C3.png)

**Crushed Nuts** is the most common exclusion (3 times).

#### C4. Generate an order item for each record in the `customer_orders` table in one of these formats: `Choco Crunch Sundae`, `Choco Crunch Sundae - Exclude Crushed Nuts`, `Berry Swirl Cup - Extra Chocolate Sauce`, `Choco Crunch Sundae - Exclude Whipped Cream - Extra Cherry, Caramel Drizzle`.

```sql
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
```

**Answer:**

![C4 result](images/C4.png)

13 rows, one per ordered dessert. The two desserts in order 4 may appear in either order.

#### C5. Generate an alphabetically ordered, comma-separated ingredient list for each order and add a `2x` in front of any ingredient that appears twice. For example: `Choco Crunch Sundae: 2xCaramel Drizzle, Cherry, ..., Whipped Cream`.

```sql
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
```

**Answer:**

![C5 result](images/C5.png)

An extra of an ingredient that is already in the recipe gives a `2x` prefix, for example extra Caramel Drizzle on a Choco Crunch Sundae gives `2xCaramel Drizzle`. An extra that is not in the recipe, such as Chocolate Sauce on a Berry Swirl Cup, appears once.

#### C6. What is the total quantity of each ingredient used in all delivered desserts, sorted by most frequent first?

```sql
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
```

**Answer:**

![C6 result](images/C6.png)

**Cherry** is the most used ingredient in delivered desserts (12 units), followed by Vanilla Ice Cream and Whipped Cream (11 each). All quantities add up to 83.

#### C7. Allergy check: which customers excluded Crushed Nuts, and how many of those nut-free desserts were delivered?

```sql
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
```

**Answer:**

![C7 result](images/C7.png)

Customers 203, 204 and 206 each excluded Crushed Nuts once, and all three of those desserts were delivered.

### D. Pricing and Ratings

#### D1. If a Choco Crunch Sundae costs $8 and a Berry Swirl Cup costs $7, with no charge for changes and no delivery fee, how much money has Scoop Dash made so far?

```sql
SELECT SUM(p.price) AS total_revenue
FROM customer_orders_temp AS c
JOIN runner_orders_temp AS r
  ON c.order_id = r.order_id
JOIN dessert_prices AS p
  ON c.dessert_id = p.dessert_id
WHERE r.cancellation IS NULL;
```

**Answer:**

![D1 result](images/D1.png)

Scoop Dash has made **$85** from delivered orders (8 x $8 + 3 x $7).

#### D2. What if there was an additional $1 charge for every extra topping?

```sql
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
```

**Answer:**

![D2 result](images/D2.png)

Revenue would be **$91**: the base $85 plus $6 for 6 extra toppings on delivered desserts.

#### D3. What if the first extra on a dessert is free and each additional extra costs $1?

```sql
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
```

**Answer:**

![D3 result](images/D3.png)

Revenue would be **$86**: only the first dessert in order 4 has more than one extra, so just $1 is charged.

#### D4. The team wants a ratings system so customers can rate their runner. Design a new table, write its schema, and insert your own 1 to 5 rating for each successful order.

```sql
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
```

**Answer:**

![D4 result](images/D4.png)

`order_id` is the primary key (one rating per order) and a `CHECK` constraint keeps the rating between 1 and 5. The ratings are sample data I made up for this exercise.

#### D5. Using the new table, join all the information together for successful deliveries: `customer_id`, `order_id`, `runner_id`, `rating`, `order_time`, `pickup_time`, time between order and pickup, delivery duration, average speed and total number of desserts.

```sql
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
```

**Answer:**

![D5 result](images/D5.png)

One combined row for each of the 8 successful deliveries.

#### D6. If prices are fixed at $8 and $7 with no cost for extras, and each runner is paid $0.35 per kilometre travelled, how much money does Scoop Dash have left after these deliveries?

```sql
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
```

**Answer:**

![D6 result](images/D6.png)

Revenue is **$85.00** and runner pay is about **$42.46** (121.3 km x $0.35), so about **$42.55** is left over. The leftover is calculated from the unrounded runner pay (42.455).

## Key Findings

- **Orders:** 10 orders and 13 desserts. 2 of the 10 orders (20%) were cancelled, so 11 desserts were delivered: 8 Choco Crunch Sundaes and 3 Berry Swirl Cups.
- **Melt risk:** Orders 3 and 8 took 35 and 40 minutes, both by Runner 2. That is 2 of Runner 2's 3 deliveries (66.67%).
- **Runner speed:** Most deliveries run at around 30 km/h. Order 7 (Runner 1) stands out at 50 km/h.
- **Prep time:** A 1-dessert order takes about 14.6 minutes to reach pickup and a 2-dessert order about 19.7 minutes (small sample of 8 delivered orders).
- **Cancellations:** Both cancellations were customer-side or shop-side, so Runner 3's 50% and Runner 4's 0% success rates are not a fair measure of runner performance.
- **Customisation:** Caramel Drizzle is the most added extra (3 times) and Crushed Nuts the most excluded ingredient (3 times). Customers 204 and 206 customised every dessert delivered to them.
- **Ingredient usage:** Cherry is the most used ingredient across delivered desserts (12 units).
- **Revenue:** Delivered orders earned $85. After paying runners $0.35 per km (121.3 km, about $42.46), about $42.55 is left. With a $1 charge per extra, revenue would be $91, and with the first extra free it would be $86.

## SQL Skills Demonstrated

- Data cleaning with `NULLIF`, `REGEXP_REPLACE`, `TRIM` and type casting
- Joins across multiple tables and CTEs
- Conditional aggregation with `CASE WHEN` and `COUNT(*) FILTER`
- Date and time functions: `EXTRACT`, `TO_CHAR`, date arithmetic
- String functions: `REGEXP_SPLIT_TO_TABLE`, `STRING_AGG`, `STRING_TO_ARRAY`
- Table design with a `CHECK` constraint
- Deduplicating multi-item orders before averaging

**Tools:** PostgreSQL and pgAdmin.

**Credits:** Case study structure inspired by the [8 Week SQL Challenge](https://8weeksqlchallenge.com) by Danny Ma.
