# Data

The raw Olist CSVs are **not** committed to this repository (they are large, and the dataset licence is CC BY-NC-SA 4.0 — non-commercial, share-alike).

Download them from Kaggle:

**Brazilian E-Commerce Public Dataset by Olist**
https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce

Unzip into `data/raw/` so these files exist:

- `olist_orders_dataset.csv`
- `olist_customers_dataset.csv`
- `olist_order_items_dataset.csv`
- `olist_order_payments_dataset.csv`
- `olist_products_dataset.csv`
- `product_category_name_translation.csv`

(The geolocation, reviews, and sellers files in the download are not used in this project.)

Then run from the project root:

```bash
python3 analysis.py --data-dir data/raw
```
