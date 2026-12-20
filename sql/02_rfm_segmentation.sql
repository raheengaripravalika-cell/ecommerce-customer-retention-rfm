-- ============================================================
-- Project 1b: RFM segmentation
-- RFM scores every customer on three things:
--   Recency   = days since their last order (smaller = better)
--   Frequency = how many delivered orders they placed
--   Monetary  = total amount they paid
-- Then we group customers into named segments a marketing team
-- can act on (e.g. win back dormant customers, reward repeat
-- buyers).
-- ============================================================

WITH order_payments AS (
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
snapshot AS (
    -- "Today" for this analysis = day after the last order in
    -- the data, so recency is measured consistently.
    SELECT date(MAX(purchase_ts), '+1 day') AS snapshot_date
    FROM delivered_orders
),
rfm AS (
    SELECT
        d.customer_unique_id,
        CAST(julianday(s.snapshot_date)
             - julianday(MAX(d.purchase_ts)) AS INTEGER)
            AS recency_days,
        COUNT(*) AS frequency,
        ROUND(SUM(d.order_revenue), 2) AS monetary_brl
    FROM delivered_orders d
    CROSS JOIN snapshot s
    GROUP BY d.customer_unique_id, s.snapshot_date
),
scored AS (
    SELECT
        *,
        -- NTILE(5) splits customers into 5 equal groups.
        -- Recency is sorted descending so the most recent
        -- customers land in group 5 (best score).
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY monetary_brl ASC) AS m_score,
        -- Frequency cannot use quintiles here: about 97% of
        -- customers ordered only once, so a quintile split
        -- would be meaningless. Use simple rules instead.
        CASE
            WHEN frequency = 1 THEN 1
            WHEN frequency = 2 THEN 3
            WHEN frequency = 3 THEN 4
            ELSE 5
        END AS f_score
    FROM rfm
),
segmented AS (
    SELECT
        *,
        CASE
            WHEN frequency >= 2 AND r_score >= 4 AND m_score >= 4
                THEN 'Champions (repeat, recent, high spend)'
            WHEN frequency >= 2
                THEN 'Repeat buyers'
            WHEN frequency = 1 AND m_score = 5 AND r_score >= 3
                THEN 'Big one-time spenders'
            WHEN frequency = 1 AND r_score >= 4
                THEN 'Recent one-time buyers'
            WHEN r_score <= 2
                THEN 'Dormant / at risk'
            ELSE 'Regular one-time buyers'
        END AS segment
    FROM scored
)
SELECT
    segment,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)
        AS pct_of_customers,
    ROUND(SUM(monetary_brl), 2) AS revenue_brl,
    ROUND(100.0 * SUM(monetary_brl)
          / SUM(SUM(monetary_brl)) OVER (), 2) AS pct_of_revenue,
    ROUND(AVG(monetary_brl), 2) AS avg_spend_per_customer_brl,
    ROUND(AVG(recency_days), 0) AS avg_recency_days,
    ROUND(AVG(frequency), 2) AS avg_orders
FROM segmented
GROUP BY segment
ORDER BY revenue_brl DESC;
