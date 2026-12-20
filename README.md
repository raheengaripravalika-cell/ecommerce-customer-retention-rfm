# E-commerce Customer Retention & RFM Analysis

**Tools:** SQL (SQLite/DuckDB-compatible), Python (Pandas, Matplotlib)
**Dataset:** [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle) — anonymised real orders from a Brazilian marketplace, 2016–2018. Licence: CC BY-NC-SA 4.0 (non-commercial, share-alike), so this project is for portfolio/learning use.

## Business problem

The marketplace is growing fast — delivered orders rose from 750 in Jan 2017 to a peak of 7,289 in Nov 2017 — but is that growth built on customers who come back, or on constantly finding new ones? This project measures **repeat purchase behaviour** (this is a marketplace, not a subscription, so "retention/repeat rate" is the right term, not "churn") and segments customers with RFM so a marketing team knows who to reward, who to nudge, and who to win back.

## Data and definitions

| Table | Rows |
|---|---:|
| orders | 99,441 |
| customers | 99,441 |
| order_items | 112,650 |
| payments | 103,886 |
| products | 32,951 |
| category_translation | 71 |

Definitions that matter (and are easy to get wrong):

- **`customer_unique_id` is the real customer key.** In Olist, `customer_id` is different for every order, so joining on it would make every customer look like a one-time buyer.
- Only **delivered** orders count as purchases: 96,478 orders from **93,358 unique customers**.
- Revenue = sum of `payment_value` per order (an order can have multiple payment rows). Total delivered revenue: **R$ 15.42 million**, average order value **R$ 159.85**.
- A **cohort** is the month of a customer's first delivered order. Cohort repeat rates are only reported for cohorts observable for a full 90 days (up to 2018-05; last delivered order is 2018-08-29), otherwise recent cohorts would look artificially bad.

## Method

1. [`sql/01_cohort_retention.sql`](sql/01_cohort_retention.sql) — ranks each customer's orders with `ROW_NUMBER()`/`LAG()` window functions, finds first and second purchase dates, and calculates the % of each monthly cohort buying again within 30/60/90 days.
2. [`sql/02_rfm_segmentation.sql`](sql/02_rfm_segmentation.sql) — Recency (days since last order, snapshot 2018-08-30), Frequency (delivered orders), Monetary (total paid). Recency and Monetary are scored in quintiles with `NTILE(5)`; Frequency uses simple rules because ~97% of customers ordered once, making quintiles meaningless.
3. [`sql/03_monthly_repeat_category.sql`](sql/03_monthly_repeat_category.sql) — monthly orders/revenue, repeat vs one-time comparison, top categories.
4. [`analysis.py`](analysis.py) — loads the CSVs into SQLite, runs the SQL, saves result tables to `outputs/`, and draws the charts below.

## Key findings

1. **Almost nobody comes back.** Only **2,801 of 93,358 customers (3.0%)** placed a second delivered order. 97.0% bought exactly once.
2. **Repeat customers are worth about twice as much.** They are 3.0% of customers but 5.6% of revenue, spending **R$ 308.59 per customer vs R$ 160.76** for one-time buyers (1.9×).
3. **When customers do return, they return quickly.** The median gap to the second order is **29 days**, and **50.4%** of repeat customers came back within 30 days. Across Jan 2017–May 2018 cohorts, on average **1.78%** repeated within 30 days, **2.13%** within 60 days, and **2.39%** within 90 days — most of the repeat behaviour that will ever happen shows up in the first month.
4. **Growth is acquisition-led, not retention-led.** Monthly delivered orders grew roughly 8–10× during 2017 while cohort repeat rates stayed flat around 2%. The business is buying growth with new customers.
5. **RFM shows where the money sits.** "Big one-time spenders" are only 10.9% of customers but 28.9% of revenue (avg R$ 437.76 each) — converting even a fraction of them to a second purchase is the highest-leverage target. "Champions" (repeat, recent, high spend) are just 985 customers (1.1%) contributing 2.4% of revenue. The largest group, "Dormant / at risk" (38.9% of customers, last order ~394 days ago on average), is mostly one-time buyers from early cohorts.
6. **Top categories by item revenue:** health & beauty (R$ 1.23M), watches & gifts (R$ 1.17M), bed/bath/table (R$ 1.02M), sports & leisure (R$ 0.95M).

![Cohort repeat-purchase rate](charts/01_cohort_retention.svg)
![RFM segments](charts/02_rfm_segments.svg)
![Monthly orders and revenue](charts/03_monthly_orders_revenue.svg)
![Repeat vs one-time customers](charts/04_repeat_vs_onetime.svg)

## Recommendations

1. **Run a 30-day second-purchase programme.** Half of all repeat purchases happen within a month of the first, so post-purchase emails/recommendations and a small second-order incentive should be concentrated in days 7–30, then measured against a holdout group. Illustrative sizing: lifting the repeat rate by 1 percentage point (~934 more repeat customers) at today's repeat-vs-one-time spend difference is worth roughly **R$ 138k** in revenue over a similar period — a hypothesis to test, not a promise.
2. **Target "Big one-time spenders" first.** They already proved willingness to spend (avg R$ 437.76); personalised category recommendations and early access are cheaper than acquiring new high spenders.
3. **Stop spending heavily on dormant one-time buyers.** With a 3% repeat rate and ~394-day average recency, broad win-back discounts to this group are unlikely to pay back; test small, cheap reactivation first and reallocate budget to the 30-day window.

## How to reproduce

```bash
# 1. Download the dataset (see data/README.md) into data/raw/
# 2. Install the two Python libraries used
pip install pandas matplotlib
# 3. Run the analysis (SQLite is built into Python)
python3 analysis.py --data-dir data/raw
```

Outputs land in `outputs/` (CSV tables) and `charts/` (PNG and SVG).

## Limitations

- Marketplace data, 2016–2018, Brazil only — behaviour may differ today and in other markets.
- No marketing exposure data, so this analysis cannot say *why* customers don't return (price, delivery, product range, or simply one-off needs) — it measures the size and timing of the problem.
- Repeat rates for recent cohorts are right-censored; the 90-day observability rule handles the cohort chart, but "repeat ever" comparisons across cohorts are still biased toward older cohorts.
- Revenue uses payment value, which includes freight and instalment effects; it is not profit.
- ~1.4% of delivered items have no English category name and appear as "unknown" in the category table.
