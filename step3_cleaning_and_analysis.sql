-- FOOD DELIVERY RETENTION: Step 3 SQL (SQLite syntax)
-- Tables: customers, orders_raw (from orders.csv), complaints

-- 1.1 Look at the raw data
-- Why: SELECT * shows every column. LIMIT 5 keeps it to 5 rows.
SELECT * FROM orders_raw LIMIT 5;

-- 1.2 Count rows and unique orders
-- Why: If these two numbers differ, duplicates exist.
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_orders FROM orders_raw;

-- 2.1 CLEAN: build orders_clean
-- Why: One query fixes all 4 problems: DISTINCT removes duplicates, CASE standardizes labels and blanks impossible times, COALESCE+JOIN fills missing zone.
CREATE TABLE orders_clean AS
SELECT DISTINCT
  o.order_id, o.customer_id, o.order_datetime,
  COALESCE(o.zone, c.zone) AS zone,
  o.restaurant_category, o.order_value, o.delivery_fee, o.coupon_used, o.discount_amount,
  CASE WHEN LOWER(TRIM(o.payment_method)) IN ('upi') THEN 'UPI'
       WHEN LOWER(TRIM(o.payment_method)) IN ('card') THEN 'Card'
       WHEN LOWER(TRIM(o.payment_method)) IN ('cod','cash on delivery') THEN 'COD'
       WHEN LOWER(TRIM(o.payment_method)) IN ('wallet') THEN 'Wallet'
       ELSE 'Unknown' END AS payment_method,
  o.order_status,
  CASE WHEN o.delivery_time_min BETWEEN 5 AND 300 THEN o.delivery_time_min ELSE NULL END AS delivery_time_min,
  o.rating, o.cancellation_reason
FROM orders_raw o
LEFT JOIN customers c ON o.customer_id = c.customer_id;

-- 2.2 Check the cleaning worked
-- Why: Row count should now be 10,589, and no label problems should remain.
SELECT COUNT(*) AS rows_after_cleaning,
  SUM(CASE WHEN zone IS NULL THEN 1 ELSE 0 END) AS missing_zone,
  SUM(CASE WHEN payment_method='Unknown' THEN 1 ELSE 0 END) AS unknown_payment,
  MIN(delivery_time_min) AS min_time, MAX(delivery_time_min) AS max_time
FROM orders_clean;

-- 3.1 Build one row per customer: first order and did they come back?
-- Why: ROW_NUMBER() numbers each customer's orders by time; rn=1 is the first. EXISTS checks for another order within 30 days. This is the core of your repeat-order KPI.
CREATE TABLE cust_first AS
WITH ranked AS (
  SELECT o.*, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_datetime) AS rn
  FROM orders_clean o)
SELECT r.customer_id,
  strftime('%Y-%m', c.signup_date) AS signup_month,
  c.acquisition_channel,
  r.zone, r.order_status AS first_status, r.delivery_time_min AS first_delivery_time,
  r.delivery_fee AS first_fee, r.coupon_used AS first_coupon,
  CASE WHEN EXISTS (
     SELECT 1 FROM orders_clean o2
     WHERE o2.customer_id = r.customer_id
       AND o2.order_datetime > r.order_datetime
       AND julianday(o2.order_datetime) - julianday(r.order_datetime) <= 30)
  THEN 1 ELSE 0 END AS repeat_30d
FROM ranked r JOIN customers c ON r.customer_id = c.customer_id
WHERE r.rn = 1;

-- 4.1 The headline KPI: repeat rate by signup month
-- Why: AVG of a 0/1 column = the percentage of 1s. GROUP BY makes one row per month.
SELECT signup_month, COUNT(*) AS new_customers,
  ROUND(100.0*AVG(repeat_30d),1) AS repeat_rate_pct
FROM cust_first GROUP BY signup_month ORDER BY signup_month;

-- 4.2 Before vs after June
-- Why: Splits the 11 months into two periods so we can compare.
SELECT CASE WHEN signup_month < '2026-06' THEN 'A. Dec-May' ELSE 'B. Jun-Oct' END AS period,
  COUNT(*) AS new_customers, ROUND(100.0*AVG(repeat_30d),1) AS repeat_rate_pct
FROM cust_first GROUP BY period;

-- 5.1 Does the first delivery experience matter?
-- Why: Buckets the first order's delivery time. This tests the hypothesis "slow first delivery = no second order".
SELECT CASE WHEN first_status='Cancelled' THEN 'E. Cancelled'
            WHEN first_delivery_time <= 30 THEN 'A. Up to 30 min'
            WHEN first_delivery_time <= 40 THEN 'B. 31-40 min'
            WHEN first_delivery_time <= 50 THEN 'C. 41-50 min'
            ELSE 'D. Over 50 min' END AS first_order_experience,
  COUNT(*) AS customers, ROUND(100.0*AVG(repeat_30d),1) AS repeat_rate_pct
FROM cust_first GROUP BY first_order_experience ORDER BY first_order_experience;

-- 5.2 Did delivery get slower? Average delivery time by zone, before vs after June
-- Why: Looks at ALL delivered orders, not just first orders.
SELECT zone,
  ROUND(AVG(CASE WHEN order_datetime <  '2026-06-01' THEN delivery_time_min END),1) AS avg_min_before_june,
  ROUND(AVG(CASE WHEN order_datetime >= '2026-08-01' THEN delivery_time_min END),1) AS avg_min_aug_onward
FROM orders_clean WHERE order_status='Delivered' GROUP BY zone ORDER BY avg_min_aug_onward DESC;

-- 5.3 Cancellation rate by zone, before vs after June
-- Why: Cancelled first orders almost never lead to a second order.
SELECT zone,
  ROUND(100.0*AVG(CASE WHEN order_datetime <  '2026-06-01' THEN (order_status='Cancelled') END),1) AS cancel_pct_before,
  ROUND(100.0*AVG(CASE WHEN order_datetime >= '2026-06-01' THEN (order_status='Cancelled') END),1) AS cancel_pct_after
FROM orders_clean GROUP BY zone ORDER BY cancel_pct_after DESC;

-- 5.4 Repeat rate by zone, before vs after June
-- Why: Which zones are driving the drop?
SELECT zone,
  ROUND(100.0*AVG(CASE WHEN signup_month <  '2026-06' THEN repeat_30d END),1) AS repeat_pct_before,
  ROUND(100.0*AVG(CASE WHEN signup_month >= '2026-06' THEN repeat_30d END),1) AS repeat_pct_after
FROM cust_first GROUP BY zone ORDER BY repeat_pct_after;

-- 6.1 Do first-order coupons help?
-- Why: Compares customers who used a coupon vs not.
SELECT first_coupon, COUNT(*) AS customers, ROUND(100.0*AVG(repeat_30d),1) AS repeat_rate_pct
FROM cust_first GROUP BY first_coupon;

-- 6.2 Does the delivery fee on the first order matter?
-- Why: Free vs paid delivery.
SELECT CASE WHEN first_fee=0 THEN 'Free delivery' WHEN first_fee<=30 THEN 'Fee up to 30' ELSE 'Fee over 30' END AS fee_band,
  COUNT(*) AS customers, ROUND(100.0*AVG(repeat_30d),1) AS repeat_rate_pct
FROM cust_first GROUP BY fee_band ORDER BY MIN(first_fee);

-- 6.3 Acquisition channel
-- Why: Is a particular channel bringing lower-quality customers?
SELECT acquisition_channel, COUNT(*) AS customers, ROUND(100.0*AVG(repeat_30d),1) AS repeat_rate_pct
FROM cust_first GROUP BY acquisition_channel ORDER BY repeat_rate_pct DESC;

-- 7.1 What do customers complain about, before vs after June?
-- Why: Shares of each complaint type. Uses a JOIN to get the order date.
SELECT cm.category,
  SUM(CASE WHEN o.order_datetime <  '2026-06-01' THEN 1 ELSE 0 END) AS complaints_before,
  SUM(CASE WHEN o.order_datetime >= '2026-06-01' THEN 1 ELSE 0 END) AS complaints_after
FROM complaints cm JOIN orders_clean o ON cm.order_id = o.order_id
GROUP BY cm.category ORDER BY complaints_after DESC;

-- 7.2 Complaint rate per 100 orders, before vs after June
-- Why: Raw counts mislead because order volume grew; rates are fairer.
SELECT CASE WHEN o.order_datetime < '2026-06-01' THEN 'A. Dec-May' ELSE 'B. Jun-Nov' END AS period,
  COUNT(DISTINCT o.order_id) AS orders, COUNT(cm.complaint_id) AS complaints,
  ROUND(100.0*COUNT(cm.complaint_id)/COUNT(DISTINCT o.order_id),2) AS complaints_per_100_orders
FROM orders_clean o LEFT JOIN complaints cm ON o.order_id=cm.order_id GROUP BY period;

