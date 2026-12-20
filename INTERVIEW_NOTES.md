# Interview Notes — E-commerce Retention & RFM Project

For Blessy: learn this well enough to say it in your own words. Every number below comes from running `analysis.py` on the real Olist data.

## 2-minute walkthrough

"I analysed the Olist Brazilian e-commerce dataset — about 99,000 orders from 2016 to 2018 — to answer one question: does this marketplace grow because customers come back, or because it keeps finding new ones?

First, a data trap I had to avoid: in Olist, `customer_id` changes with every order, so the real customer key is `customer_unique_id`. If you join on the wrong one, every customer looks like a one-time buyer. I filtered to delivered orders only — 96,478 orders from 93,358 unique customers, about R$ 15.4 million in revenue.

Then I built monthly cohorts in SQL using window functions — `ROW_NUMBER` to rank each customer's orders and find their first and second purchase — and measured what percentage of each cohort bought again within 30, 60, and 90 days. I only compared cohorts I could observe for a full 90 days, otherwise recent cohorts look unfairly bad.

The headline finding: only 3% of customers ever placed a second order. But those repeat customers spend almost twice as much per person — R$ 309 versus R$ 161 — and when they do come back, it's fast: median 29 days, half within the first month.

I also segmented customers with RFM — recency, frequency, monetary. The most actionable group was 'big one-time spenders': about 11% of customers but 29% of revenue. My recommendation was a second-purchase programme concentrated in the first 30 days, targeted first at those big one-time spenders, tested against a holdout group rather than assumed to work."

## Likely questions and answers

**Why do you call it retention/repeat rate and not churn?**
Churn implies a subscription or contract that a customer cancels. This is a marketplace — nobody cancels, they just don't come back. So the honest metric is repeat-purchase rate within a time window.

**What was the trickiest part of the data?**
The customer key. `customer_id` is per-order; `customer_unique_id` is per-person. Also, one order can have multiple payment rows, so revenue has to be summed per order first or you double-count. And about 1.4% of items have no English category name.

**Why only delivered orders?**
Cancelled or unavailable orders never became a purchase, so including them would inflate customer counts and distort repeat rates. Delivered is the cleanest definition of "bought".

**Why did you limit cohorts to May 2018?**
Right-censoring. The data ends in August 2018, so a July 2018 cohort hasn't had 90 days to repeat yet. Comparing its 90-day rate with a 2017 cohort would be unfair. I required a full 90-day observation window.

**Why didn't you use quintiles for Frequency in RFM?**
Because 97% of customers ordered exactly once. Quintiles would split identical customers into different score groups randomly. I used rule-based frequency scores (1 order = 1, 2 orders = 3, 3 = 4, 4+ = 5) and quintiles only for Recency and Monetary, where the spread is real.

**Your repeat rate is only 3% — is that realistic?**
Yes, for this dataset. Olist is a marketplace where many purchases are one-off needs, and the low repeat rate is a known characteristic of this public dataset. I sanity-checked it two ways: customer order counts (90,557 of 93,358 customers ordered once) and the cohort table.

**What would you do next with more data/time?**
Three things: (1) join review scores and delivery times to test whether late delivery or bad reviews predict not returning; (2) look at repeat rate by first-purchase category — some categories naturally repeat, like health & beauty; (3) if marketing exposure data existed, measure whether campaigns actually lift the 30-day repeat rate using a holdout test.

**How did you build the charts?**
Python with Matplotlib, reading the SQL output tables. The SQL does the analysis; Python loads the CSVs into SQLite, runs the queries, saves the outputs, and plots. SQLite is built into Python, so it runs anywhere, including my Mac.

**What business decision does this support?**
Where to spend retention budget: the first 30 days after purchase, aimed at big one-time spenders, instead of broad win-back discounts to dormant customers who last bought over a year ago.

## Numbers to memorise

- 99,441 orders → 96,478 delivered → 93,358 unique customers
- Revenue R$ 15.42M, average order value R$ 159.85
- Repeat customers: 2,801 = 3.0% of customers, 5.6% of revenue
- Spend per customer: repeat R$ 308.59 vs one-time R$ 160.76
- Cohort repeat: 1.78% (30d), 2.13% (60d), 2.39% (90d), average Jan 2017–May 2018 cohorts
- Median time to second order: 29 days; 50.4% of repeaters return within 30 days
- Big one-time spenders: 10.9% of customers, 28.9% of revenue, avg R$ 437.76
- Champions: 985 customers, 2.4% of revenue
