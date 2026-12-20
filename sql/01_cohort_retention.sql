-- ============================================================
-- Project 1a: Monthly cohort retention (repeat purchase)
-- Question: Of the customers who bought for the first time in a
-- given month, how many bought again within 30 / 60 / 90 days?
--
-- Key idea: in the Olist data, customer_id changes with every
-- order. customer_unique_id is the real customer key, so every
-- customer-level calculation must join through it.
-- Only delivered orders count as a purchase.
-- ============================================================

WITH order_payments AS (
    -- One row per order: total amount paid (an order can have
    -- several payment rows, e.g. voucher + credit card).
    SELECT order_id, SUM(payment_value) AS order_revenue
    FROM payments
    GROUP BY order_id
),
delivered_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp AS purchase_ts,
        COALESCE(p.order_revenue, 0) AS order_revenue
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    LEFT JOIN order_payments p ON p.order_id = o.order_id
    WHERE o.order_status = 'delivered'
),
ranked_orders AS (
    -- Number each customer's orders in time order (1st, 2nd, ...).
    -- LAG() also gives the previous order date, so we can measure
    -- the gap between purchases.
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_unique_id ORDER BY purchase_ts
        ) AS order_number,
        LAG(purchase_ts) OVER (
            PARTITION BY customer_unique_id ORDER BY purchase_ts
        ) AS previous_purchase_ts
    FROM delivered_orders
),
customer_first_second AS (
    -- One row per customer: first purchase date (= their cohort)
    -- and second purchase date (NULL if they never came back).
    SELECT
        customer_unique_id,
        MIN(purchase_ts) AS first_purchase_ts,
        MIN(CASE WHEN order_number = 2 THEN purchase_ts END)
            AS second_purchase_ts,
        COUNT(*) AS total_orders,
        SUM(order_revenue) AS total_revenue
    FROM ranked_orders
    GROUP BY customer_unique_id
)
SELECT
    strftime('%Y-%m', first_purchase_ts) AS cohort_month,
    COUNT(*) AS new_customers,
    -- Repeat rate = share of the cohort whose 2nd order came
    -- within X days of the 1st. julianday() turns dates into
    -- numbers so we can subtract them.
    ROUND(100.0 * AVG(
        CASE WHEN second_purchase_ts IS NOT NULL
              AND julianday(second_purchase_ts)
                  - julianday(first_purchase_ts) <= 30
             THEN 1 ELSE 0 END), 2) AS repeat_within_30d_pct,
    ROUND(100.0 * AVG(
        CASE WHEN second_purchase_ts IS NOT NULL
              AND julianday(second_purchase_ts)
                  - julianday(first_purchase_ts) <= 60
             THEN 1 ELSE 0 END), 2) AS repeat_within_60d_pct,
    ROUND(100.0 * AVG(
        CASE WHEN second_purchase_ts IS NOT NULL
              AND julianday(second_purchase_ts)
                  - julianday(first_purchase_ts) <= 90
             THEN 1 ELSE 0 END), 2) AS repeat_within_90d_pct,
    ROUND(100.0 * AVG(
        CASE WHEN total_orders >= 2 THEN 1 ELSE 0 END), 2)
        AS repeat_ever_pct,
    ROUND(SUM(total_revenue), 2) AS cohort_revenue_brl
FROM customer_first_second
-- Fair comparison rule: only keep cohorts we could observe for
-- a full 90 days. The last delivered order is 2018-08-29, so
-- cohorts after 2018-05 would look artificially bad.
WHERE strftime('%Y-%m', first_purchase_ts) <= '2018-05'
GROUP BY cohort_month
ORDER BY cohort_month;
