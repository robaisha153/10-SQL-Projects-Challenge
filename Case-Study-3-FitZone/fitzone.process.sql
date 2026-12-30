-- Q1. Total members
SELECT COUNT(DISTINCT customer_id) AS total_members
FROM fitzone.subscriptions;

-- Q2. Free trials per month in 2026
SELECT DATE_TRUNC('month', start_date)::date AS month_start, COUNT(*) AS free_trials
FROM fitzone.subscriptions
WHERE plan_id = 0 AND start_date BETWEEN '2026-01-01' AND '2026-12-31'
GROUP BY month_start
ORDER BY month_start;

-- Q3. Plan starts after 30 June 2026
SELECT p.plan_id, p.plan_name, COUNT(*) AS plan_starts
FROM fitzone.subscriptions AS s
JOIN fitzone.plans AS p ON s.plan_id = p.plan_id
WHERE s.start_date > '2026-06-30'
GROUP BY p.plan_id, p.plan_name
ORDER BY p.plan_id;

-- Q4. Cancelled members and percentage
SELECT COUNT(DISTINCT customer_id) FILTER (WHERE plan_id = 4) AS churned_members,
       ROUND(100.0 * COUNT(DISTINCT customer_id) FILTER (WHERE plan_id = 4)
             / COUNT(DISTINCT customer_id), 1) AS churn_percentage
FROM fitzone.subscriptions;

-- Q5. Cancelled straight after the free trial
WITH journey AS (
  SELECT customer_id, plan_id,
         LEAD(plan_id) OVER (PARTITION BY customer_id ORDER BY start_date) AS next_plan
  FROM fitzone.subscriptions
)
SELECT COUNT(*) FILTER (WHERE next_plan = 4) AS churned_after_trial,
       ROUND(100.0 * COUNT(*) FILTER (WHERE next_plan = 4) / COUNT(*)) AS percentage
FROM journey
WHERE plan_id = 0;

-- Q6. Plan chosen after the free trial
WITH journey AS (
  SELECT customer_id, plan_id,
         LEAD(plan_id) OVER (PARTITION BY customer_id ORDER BY start_date) AS next_plan
  FROM fitzone.subscriptions
)
SELECT p.plan_name, COUNT(*) AS members,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS percentage
FROM journey AS j
JOIN fitzone.plans AS p ON j.next_plan = p.plan_id
WHERE j.plan_id = 0
GROUP BY p.plan_id, p.plan_name
ORDER BY p.plan_id;

-- Q7. Members on each plan on 30 June 2026
WITH latest AS (
  SELECT customer_id, plan_id,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY start_date DESC) AS rn
  FROM fitzone.subscriptions
  WHERE start_date <= '2026-06-30'
)
SELECT p.plan_name, COUNT(l.customer_id) AS members,
       ROUND(100.0 * COUNT(l.customer_id) / SUM(COUNT(l.customer_id)) OVER (), 1) AS percentage
FROM fitzone.plans AS p
LEFT JOIN latest AS l ON p.plan_id = l.plan_id AND l.rn = 1
GROUP BY p.plan_id, p.plan_name
ORDER BY p.plan_id;

-- Q8. Members who moved to Pro Annual in 2026
SELECT COUNT(DISTINCT customer_id) AS annual_members
FROM fitzone.subscriptions
WHERE plan_id = 3 AND start_date BETWEEN '2026-01-01' AND '2026-12-31';

-- Q9. Average days from joining to Pro Annual
SELECT ROUND(AVG(a.start_date - t.start_date)) AS avg_days
FROM fitzone.subscriptions AS t
JOIN fitzone.subscriptions AS a ON t.customer_id = a.customer_id
WHERE t.plan_id = 0 AND a.plan_id = 3;

-- Q10. Upgrade time in 30-day groups
WITH gaps AS (
  SELECT a.start_date - t.start_date AS days
  FROM fitzone.subscriptions AS t
  JOIN fitzone.subscriptions AS a ON t.customer_id = a.customer_id
  WHERE t.plan_id = 0 AND a.plan_id = 3
), buckets AS (
  SELECT GREATEST((days - 1) / 30, 0) AS b FROM gaps
)
SELECT CASE WHEN b = 0 THEN '0-30 days'
            ELSE (b * 30 + 1) || '-' || ((b + 1) * 30) || ' days' END AS day_group,
       COUNT(*) AS members
FROM buckets
GROUP BY b
ORDER BY b;

-- Q11. Downgrades from Pro Monthly to Basic Monthly in 2026
WITH journey AS (
  SELECT customer_id, plan_id,
         LEAD(plan_id) OVER (PARTITION BY customer_id ORDER BY start_date) AS next_plan,
         LEAD(start_date) OVER (PARTITION BY customer_id ORDER BY start_date) AS next_date
  FROM fitzone.subscriptions
)
SELECT COUNT(*) AS downgraded_members
FROM journey
WHERE plan_id = 2 AND next_plan = 1
  AND next_date BETWEEN '2026-01-01' AND '2026-12-31';