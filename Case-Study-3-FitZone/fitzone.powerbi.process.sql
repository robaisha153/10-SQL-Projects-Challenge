CREATE OR REPLACE VIEW fitzone.v_monthly_trials AS
SELECT DATE_TRUNC('month', start_date)::date AS month_start, COUNT(*) AS free_trials
FROM fitzone.subscriptions
WHERE plan_id = 0
GROUP BY month_start;

CREATE OR REPLACE VIEW fitzone.v_after_trial AS
WITH journey AS (
  SELECT customer_id, plan_id,
         LEAD(plan_id) OVER (PARTITION BY customer_id ORDER BY start_date) AS next_plan
  FROM fitzone.subscriptions
)
SELECT p.plan_name, COUNT(*) AS members
FROM journey j
JOIN fitzone.plans p ON j.next_plan = p.plan_id
WHERE j.plan_id = 0
GROUP BY p.plan_name;

CREATE OR REPLACE VIEW fitzone.v_status_june AS
WITH latest AS (
  SELECT customer_id, plan_id,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY start_date DESC) AS rn
  FROM fitzone.subscriptions
  WHERE start_date <= '2026-06-30'
)
SELECT p.plan_name, COUNT(*) AS members
FROM latest l
JOIN fitzone.plans p ON l.plan_id = p.plan_id
WHERE l.rn = 1
GROUP BY p.plan_name;

CREATE OR REPLACE VIEW fitzone.v_upgrade_groups AS
WITH gaps AS (
  SELECT GREATEST((a.start_date - t.start_date - 1) / 30, 0) AS group_no
  FROM fitzone.subscriptions t
  JOIN fitzone.subscriptions a ON t.customer_id = a.customer_id
  WHERE t.plan_id = 0 AND a.plan_id = 3
)
SELECT group_no,
       CASE WHEN group_no = 0 THEN '0-30'
            ELSE (group_no * 30 + 1) || '-' || ((group_no + 1) * 30) END AS day_group,
       COUNT(*) AS members
FROM gaps
GROUP BY group_no;