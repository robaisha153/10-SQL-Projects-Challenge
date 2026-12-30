# 🏋️ Case Study #3: FitZone
<img width="2560" height="800" alt="fitzone banner" src="https://github.com/user-attachments/assets/4c0e9c84-5b1c-4517-9264-7910d2d33b21" />
![FitZone banner](images/banner.png)

Project 3 of my **10 SQL Projects Challenge**. It analyses a gym membership business using a synthetic dataset I created.

**Tools:** PostgreSQL, pgAdmin, Power BI

## 📚 Table of Contents
- [Business Task](#business-task)
- [Entity Relationship Diagram](#entity-relationship-diagram)
- [A. Member Journey](#a-member-journey)
- [B. Data Analysis Questions](#b-data-analysis-questions)
- [Power BI Dashboard](#power-bi-dashboard)

## Business Task
FitZone is a gym that sells monthly and annual memberships, starting with a 7-day free trial. The owner wants to know how members join, upgrade, downgrade and cancel.

| plan_id | plan_name | price ($) | What the member gets |
|---|---|---|---|
| 0 | free trial | 0.00 | 7 days free |
| 1 | basic monthly | 9.90 | Gym floor only, limited hours |
| 2 | pro monthly | 19.90 | Unlimited hours and all classes |
| 3 | pro annual | 199.00 | Same as Pro, paid yearly |
| 4 | churn | NULL | Membership cancelled |

## Entity Relationship Diagram
![FitZone ERD](images/erd.png)<img width="2000" height="880" alt="ERD fitzone" src="https://github.com/user-attachments/assets/4b04f727-5193-40f8-ab65-6f5e2afca57e" />


## A. Member Journey
Describe the journeys of 8 sample members.

```sql
-- Part A: Member Journey (8 sample members)
SELECT s.customer_id, p.plan_id, p.plan_name, s.start_date
FROM fitzone.subscriptions AS s
JOIN fitzone.plans AS p ON s.plan_id = p.plan_id
WHERE s.customer_id IN (1,2,3,4,5,6,7,8)
ORDER BY s.customer_id, s.start_date;
```

**Result:**

| customer_id | plan_id | plan_name | start_date |
|---|---|---|---|
| 1 | 0 | free trial | 2026-01-05 |
| 1 | 1 | basic monthly | 2026-01-12 |
| 2 | 0 | free trial | 2026-01-20 |
| 2 | 3 | pro annual | 2026-01-27 |
| 3 | 0 | free trial | 2026-02-03 |
| 3 | 4 | churn | 2026-02-10 |
| 4 | 0 | free trial | 2026-02-15 |
| 4 | 1 | basic monthly | 2026-02-22 |
| 4 | 2 | pro monthly | 2026-05-10 |
| 5 | 0 | free trial | 2026-03-01 |
| 5 | 2 | pro monthly | 2026-03-08 |
| 5 | 4 | churn | 2026-06-19 |
| 6 | 0 | free trial | 2026-03-18 |
| 6 | 2 | pro monthly | 2026-03-25 |
| 6 | 1 | basic monthly | 2026-06-25 |
| 7 | 0 | free trial | 2026-04-02 |
| 7 | 1 | basic monthly | 2026-04-09 |
| 7 | 3 | pro annual | 2026-08-14 |
| 8 | 0 | free trial | 2026-05-11 |
| 8 | 2 | pro monthly | 2026-05-18 |
| 8 | 3 | pro annual | 2026-09-18 |

| Member | Journey in 2026 |
|---|---|
| 1 | Started a free trial on 5 January and moved to Basic Monthly on 12 January. |
| 2 | Started a trial on 20 January and went straight to Pro Annual on 27 January. |
| 3 | Started a trial on 3 February and cancelled on 10 February. |
| 4 | Trial on 15 February, Basic Monthly on 22 February, upgraded to Pro Monthly on 10 May. |
| 5 | Trial on 1 March, Pro Monthly on 8 March, cancelled on 19 June. |
| 6 | Trial on 18 March, Pro Monthly on 25 March, downgraded to Basic Monthly on 25 June. |
| 7 | Trial on 2 April, Basic Monthly on 9 April, upgraded to Pro Annual on 14 August. |
| 8 | Trial on 11 May, Pro Monthly on 18 May, upgraded to Pro Annual on 18 September. |

## B. Data Analysis Questions

### 1. How many members has FitZone ever had?

```sql
SELECT COUNT(DISTINCT customer_id) AS total_members
FROM fitzone.subscriptions;
```

**Result:**

| total_members |
|---|
| 200 |

FitZone has had **200 members**. `DISTINCT` counts each member once.

### 2. How many free trials started in each month of 2026?

```sql
SELECT DATE_TRUNC('month', start_date)::date AS month_start, COUNT(*) AS free_trials
FROM fitzone.subscriptions
WHERE plan_id = 0 AND start_date BETWEEN '2026-01-01' AND '2026-12-31'
GROUP BY month_start
ORDER BY month_start;
```

**Result:**

| month_start | free_trials |
|---|---|
| 2026-01-01 | 15 |
| 2026-02-01 | 18 |
| 2026-03-01 | 25 |
| 2026-04-01 | 9 |
| 2026-05-01 | 24 |
| 2026-06-01 | 22 |
| 2026-07-01 | 18 |
| 2026-08-01 | 12 |
| 2026-09-01 | 23 |
| 2026-10-01 | 16 |
| 2026-11-01 | 18 |

**March** had the most trials (25) and **April** the fewest (9). The data has no trials in December.

### 3. Which plans started after 30 June 2026, and how many times?

```sql
SELECT p.plan_id, p.plan_name, COUNT(*) AS plan_starts
FROM fitzone.subscriptions AS s
JOIN fitzone.plans AS p ON s.plan_id = p.plan_id
WHERE s.start_date > '2026-06-30'
GROUP BY p.plan_id, p.plan_name
ORDER BY p.plan_id;
```

**Result:**

| plan_id | plan_name | plan_starts |
|---|---|---|
| 0 | free trial | 87 |
| 1 | basic monthly | 51 |
| 2 | pro monthly | 42 |
| 3 | pro annual | 33 |
| 4 | churn | 34 |

There were 87 free trial starts after 30 June, followed by Basic Monthly (51) and Pro Monthly (42).

### 4. How many members cancelled, and what percentage is that?

```sql
SELECT COUNT(DISTINCT customer_id) FILTER (WHERE plan_id = 4) AS churned_members,
       ROUND(100.0 * COUNT(DISTINCT customer_id) FILTER (WHERE plan_id = 4)
             / COUNT(DISTINCT customer_id), 1) AS churn_percentage
FROM fitzone.subscriptions;
```

**Result:**

| churned_members | churn_percentage |
|---|---|
| 58 | 29.0 |

**58 members (29.0%)** cancelled at some point.

### 5. How many members cancelled straight after the free trial?

```sql
WITH journey AS (
  SELECT customer_id, plan_id,
         LEAD(plan_id) OVER (PARTITION BY customer_id ORDER BY start_date) AS next_plan
  FROM fitzone.subscriptions
)
SELECT COUNT(*) FILTER (WHERE next_plan = 4) AS churned_after_trial,
       ROUND(100.0 * COUNT(*) FILTER (WHERE next_plan = 4) / COUNT(*)) AS percentage
FROM journey
WHERE plan_id = 0;
```

**Result:**

| churned_after_trial | percentage |
|---|---|
| 27 | 14.0 |

**27 members (about 14%)** cancelled straight after the trial.

### 6. Which plan did members choose after the free trial?

```sql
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
```

**Result:**

| plan_name | members | percentage |
|---|---|---|
| basic monthly | 89 | 44.5 |
| pro monthly | 66 | 33.0 |
| pro annual | 18 | 9.0 |
| churn | 27 | 13.5 |

**Basic Monthly** was the most popular choice (44.5%), followed by Pro Monthly (33.0%).

### 7. How many members were on each plan on 30 June 2026?

```sql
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
```

**Result:**

| plan_name | members | percentage |
|---|---|---|
| free trial | 8 | 7.1 |
| basic monthly | 37 | 32.7 |
| pro monthly | 37 | 32.7 |
| pro annual | 7 | 6.2 |
| churn | 24 | 21.2 |

On 30 June, 113 members had joined. Basic and Pro Monthly were level at 32.7% each.

### 8. How many members upgraded to Pro Annual in 2026?

```sql
SELECT COUNT(DISTINCT customer_id) AS annual_members
FROM fitzone.subscriptions
WHERE plan_id = 3 AND start_date BETWEEN '2026-01-01' AND '2026-12-31';
```

**Result:**

| annual_members |
|---|
| 40 |

**40 members** moved to Pro Annual.

### 9. How many days on average does it take to move to Pro Annual?

```sql
SELECT ROUND(AVG(a.start_date - t.start_date)) AS avg_days
FROM fitzone.subscriptions AS t
JOIN fitzone.subscriptions AS a ON t.customer_id = a.customer_id
WHERE t.plan_id = 0 AND a.plan_id = 3;
```

**Result:**

| avg_days |
|---|
| 71.0 |

Members who upgraded took **71 days** on average, counted from the start of the free trial.

### 10. How are upgrade times spread across 30-day groups?

```sql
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
```

**Result:**

| day_group | members |
|---|---|
| 0-30 days | 19 |
| 31-60 days | 2 |
| 61-90 days | 2 |
| 91-120 days | 3 |
| 121-150 days | 8 |
| 151-180 days | 4 |
| 241-270 days | 1 |
| 271-300 days | 1 |

The largest group is **0-30 days** (19 of 40). Groups with no members are not listed.

### 11. How many members downgraded from Pro Monthly to Basic Monthly in 2026?

```sql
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
```

**Result:**

| downgraded_members |
|---|
| 13 |

**13 downgrades** took place from Pro Monthly to Basic Monthly.

## Power BI Dashboard
![FitZone dashboard](images/dashboard.png)

The dashboard connects to PostgreSQL. These views prepare the data for the charts.

<details>
<summary>Show the SQL views</summary>

```sql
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
```

</details>

**DAX measures**
<img width="3001" height="1688" alt="dashboard" src="https://github.com/user-attachments/assets/cf4f2757-0dc2-445f-87e3-8dace6c0b8d6" />

```dax
Total Members = DISTINCTCOUNT('fitzone subscriptions'[customer_id])
Churned Members = CALCULATE([Total Members], 'fitzone subscriptions'[plan_id] = 4)
Churn Rate = DIVIDE([Churned Members], [Total Members])
Retention Rate = 1 - [Churn Rate]
Direct Cancel Rate =
DIVIDE(
    CALCULATE(SUM('fitzone v_after_trial'[members]), 'fitzone v_after_trial'[plan_name] = "churn"),
    SUM('fitzone v_after_trial'[members])
)
```
