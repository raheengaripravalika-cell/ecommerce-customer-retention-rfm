-- ============================================================
-- Project 1c: Supporting summaries
-- Run each query separately. They feed the monthly trend chart,
-- the repeat vs one-time comparison, and the category table.
-- ============================================================

-- Query 1: monthly delivered orders and revenue
WITH order_payments AS (
    SELECT order_id, SUM(payment_value) AS order_revenue
    FROM payments GROUP BY order_id
)
SELECT
    strftime('%Y-%m', o.order_purchase_timestamp) AS month,
    COUNT(*) AS delivered_orders,
    ROUND(SUM(COALESCE(p.order_revenue, 0)), 2) AS revenue_brl,
    ROUND(AVG(COALESCE(p.order_revenue, 0)), 2) AS avg_order_value_brl
FROM orders o
LEFT JOIN order_payments p ON p.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY month
ORDER BY month;

-- Query 2: repeat vs one-time customers (the headline comparison)
WITH order_payments AS (
    SELECT order_id, SUM(payment_value) AS order_revenue
    FROM payments GROUP BY order_id
),
customer_totals AS (
    SELECT
        c.customer_unique_id,
        COUNT(*) AS orders,
        SUM(COALESCE(p.order_revenue, 0)) AS revenue
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    LEFT JOIN order_payments p ON p.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT
    CASE WHEN orders >= 2 THEN 'Repeat customers'
         ELSE 'One-time customers' END AS customer_type,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)
        AS pct_of_customers,
    ROUND(SUM(revenue), 2) AS revenue_brl,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2)
        AS pct_of_revenue,
    ROUND(AVG(revenue), 2) AS avg_spend_per_customer_brl
FROM customer_totals
GROUP BY customer_type;

-- Query 3: revenue by product category (item price, delivered only)
SELECT
    COALESCE(t.product_category_name_english, 'unknown') AS category,
    COUNT(*) AS items_sold,
    ROUND(SUM(i.price), 2) AS item_revenue_brl,
    ROUND(AVG(i.price), 2) AS avg_item_price_brl
FROM order_items i
JOIN orders o ON o.order_id = i.order_id
LEFT JOIN products pr ON pr.product_id = i.product_id
LEFT JOIN category_translation t
    ON t.product_category_name = pr.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY category
ORDER BY item_revenue_brl DESC
LIMIT 10;
