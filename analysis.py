"""
E-commerce Customer Retention & RFM Analysis (Olist dataset).

What this script does, step by step:
1. Loads the raw Olist CSV files into a small SQLite database
   (SQLite is built into Python, so this runs on a Mac with no
   extra database install).
2. Runs the three SQL files in the sql/ folder.
3. Saves each result table as a CSV in outputs/.
4. Draws four charts in charts/ from those results.

Usage:
    python3 analysis.py --data-dir data/raw

Download the data first (see data/README.md). The raw CSVs are
not committed to GitHub because they are large.
"""

import argparse
import sqlite3
from pathlib import Path

import matplotlib

matplotlib.use("Agg")  # draw charts to files, no window needed
import matplotlib.pyplot as plt
import pandas as pd

BASE = Path(__file__).resolve().parent

# CSV file -> table name used in the SQL files
TABLES = {
    "olist_orders_dataset.csv": "orders",
    "olist_customers_dataset.csv": "customers",
    "olist_order_items_dataset.csv": "order_items",
    "olist_order_payments_dataset.csv": "payments",
    "olist_products_dataset.csv": "products",
    "product_category_name_translation.csv": "category_translation",
}

BLUE = "#1F4E79"
TEAL = "#2A9D8F"
ORANGE = "#E76F51"
GREY = "#8D99AE"
plt.rcParams.update(
    {"figure.dpi": 150, "axes.titlesize": 12, "axes.labelsize": 10,
     "xtick.labelsize": 9, "ytick.labelsize": 9}
)


def load_data(conn: sqlite3.Connection, data_dir: Path) -> None:
    for filename, table in TABLES.items():
        path = data_dir / filename
        if not path.exists():
            raise FileNotFoundError(
                f"Missing {path}. See data/README.md for download steps."
            )
        df = pd.read_csv(path)
        df.to_sql(table, conn, if_exists="replace", index=False)
        print(f"Loaded {table:22s} {len(df):>8,} rows")


def run_sql_file(conn: sqlite3.Connection, filename: str) -> list[pd.DataFrame]:
    """Run every query in a .sql file, return one DataFrame per query."""
    sql = (BASE / "sql" / filename).read_text()
    # Remove comment lines, then split into individual queries.
    lines = [ln for ln in sql.splitlines() if not ln.strip().startswith("--")]
    queries = [q.strip() for q in "\n".join(lines).split(";") if q.strip()]
    return [pd.read_sql_query(q, conn) for q in queries]


def save(df: pd.DataFrame, name: str) -> None:
    out = BASE / "outputs" / name
    df.to_csv(out, index=False)
    print(f"Saved outputs/{name} ({len(df)} rows)")


def chart_cohort(cohort: pd.DataFrame) -> None:
    # 2016 cohorts are tiny (marketplace just launched); start at 2017.
    d = cohort[cohort["cohort_month"] >= "2017-01"]
    fig, ax = plt.subplots(figsize=(9, 4.2))
    for col, label, color in [
        ("repeat_within_30d_pct", "Repeat within 30 days", BLUE),
        ("repeat_within_60d_pct", "Repeat within 60 days", TEAL),
        ("repeat_within_90d_pct", "Repeat within 90 days", ORANGE),
    ]:
        ax.plot(d["cohort_month"], d[col], marker="o", ms=3,
                label=label, color=color)
    ax.set_title("Cohort repeat-purchase rate by first-purchase month")
    ax.set_ylabel("% of cohort buying again")
    ax.set_xlabel("First-purchase cohort month")
    plt.setp(ax.get_xticklabels(), rotation=45, ha="right")
    ax.grid(axis="y", alpha=0.3)
    ax.legend(frameon=False, fontsize=9)
    fig.tight_layout()
    fig.savefig(BASE / "charts" / "01_cohort_retention.png")
    fig.savefig(BASE / "charts" / "01_cohort_retention.svg")
    plt.close(fig)


def chart_rfm(rfm: pd.DataFrame) -> None:
    d = rfm.sort_values("revenue_brl", ascending=True)
    labels = [s.split(" (")[0] for s in d["segment"]]
    fig, axes = plt.subplots(1, 2, figsize=(10, 4.4), sharey=True)
    axes[0].barh(labels, d["pct_of_customers"], color=GREY)
    axes[0].set_title("% of customers")
    axes[1].barh(labels, d["pct_of_revenue"], color=BLUE)
    axes[1].set_title("% of revenue")
    for ax in axes:
        ax.set_xlim(0, 45)
        ax.grid(axis="x", alpha=0.3)
        for bar in ax.patches:
            ax.text(bar.get_width() + 0.4,
                    bar.get_y() + bar.get_height() / 2,
                    f"{bar.get_width():.1f}%", va="center", fontsize=9)
    fig.suptitle("RFM segments: customer share vs revenue share")
    fig.tight_layout()
    fig.savefig(BASE / "charts" / "02_rfm_segments.png")
    fig.savefig(BASE / "charts" / "02_rfm_segments.svg")
    plt.close(fig)


def chart_monthly(monthly: pd.DataFrame) -> None:
    d = monthly[(monthly["month"] >= "2017-01")
                & (monthly["month"] <= "2018-08")]
    fig, ax1 = plt.subplots(figsize=(9, 4.2))
    ax1.bar(d["month"], d["delivered_orders"], color=GREY, alpha=0.55,
            label="Delivered orders")
    ax1.set_ylabel("Delivered orders")
    ax2 = ax1.twinx()
    ax2.plot(d["month"], d["revenue_brl"] / 1e6, color=BLUE,
             marker="o", ms=3, label="Revenue (R$ millions)")
    ax2.set_ylabel("Revenue (R$ millions)")
    ax1.set_title("Monthly delivered orders and revenue (2017-01 to 2018-08)")
    plt.setp(ax1.get_xticklabels(), rotation=45, ha="right")
    ax1.grid(axis="y", alpha=0.3)
    fig.tight_layout()
    fig.savefig(BASE / "charts" / "03_monthly_orders_revenue.png")
    fig.savefig(BASE / "charts" / "03_monthly_orders_revenue.svg")
    plt.close(fig)


def chart_repeat(repeat: pd.DataFrame) -> None:
    order = repeat.set_index("customer_type").loc[
        ["One-time customers", "Repeat customers"]]
    fig, axes = plt.subplots(1, 2, figsize=(9, 4.2))
    for ax, col, title in [
        (axes[0], "pct_of_customers", "Share of customers"),
        (axes[1], "pct_of_revenue", "Share of revenue"),
    ]:
        ax.pie(order[col], colors=[GREY, TEAL], startangle=90,
               wedgeprops={"width": 0.45},
               autopct=lambda p: f"{p:.1f}%", pctdistance=0.82,
               textprops={"fontsize": 10})
        ax.set_title(title)
    fig.legend(["One-time customers", "Repeat customers"],
               loc="lower center", ncol=2, frameon=False)
    fig.suptitle("Repeat customers are few, but spend more per person")
    fig.tight_layout()
    fig.savefig(BASE / "charts" / "04_repeat_vs_onetime.png")
    fig.savefig(BASE / "charts" / "04_repeat_vs_onetime.svg")
    plt.close(fig)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--data-dir", default=str(BASE / "data" / "raw"))
    args = parser.parse_args()

    (BASE / "outputs").mkdir(exist_ok=True)
    (BASE / "charts").mkdir(exist_ok=True)

    conn = sqlite3.connect(":memory:")
    load_data(conn, Path(args.data_dir))

    cohort = run_sql_file(conn, "01_cohort_retention.sql")[0]
    rfm = run_sql_file(conn, "02_rfm_segmentation.sql")[0]
    monthly, repeat, category = run_sql_file(
        conn, "03_monthly_repeat_category.sql")

    save(cohort, "cohort_retention.csv")
    save(rfm, "rfm_segments.csv")
    save(monthly, "monthly_orders_revenue.csv")
    save(repeat, "repeat_vs_onetime.csv")
    save(category, "top_categories.csv")

    chart_cohort(cohort)
    chart_rfm(rfm)
    chart_monthly(monthly)
    chart_repeat(repeat)
    print("Saved 4 charts in charts/")

    print("\n--- Headline numbers ---")
    print(repeat.to_string(index=False))
    print("\nCohort repeat rates (2017-01 to 2018-05 cohorts):")
    d = cohort[cohort["cohort_month"] >= "2017-01"]
    print(d[["repeat_within_30d_pct", "repeat_within_60d_pct",
             "repeat_within_90d_pct"]].mean().round(2).to_string())

    # How quickly do repeat customers come back? (median gap to 2nd order)
    gaps = pd.read_sql_query(
        """
        WITH ranked AS (
            SELECT c.customer_unique_id,
                   o.order_purchase_timestamp AS ts,
                   ROW_NUMBER() OVER (
                       PARTITION BY c.customer_unique_id
                       ORDER BY o.order_purchase_timestamp) AS rn
            FROM orders o
            JOIN customers c ON c.customer_id = o.customer_id
            WHERE o.order_status = 'delivered'
        )
        SELECT julianday(MAX(CASE WHEN rn = 2 THEN ts END))
               - julianday(MAX(CASE WHEN rn = 1 THEN ts END)) AS gap_days
        FROM ranked GROUP BY customer_unique_id
        HAVING MAX(rn) >= 2
        """, conn)["gap_days"]
    print(f"\nRepeat customers: {len(gaps):,}; median days to 2nd order: "
          f"{gaps.median():.0f}; share returning within 30 days: "
          f"{100 * (gaps <= 30).mean():.1f}%")


if __name__ == "__main__":
    main()
