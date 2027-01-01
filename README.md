# E-Commerce Order & Delivery Performance Analysis

SQL and Tableau analysis of **99,441 orders** (`2016-09` to `2018-10`) from the Brazilian E-Commerce Public Dataset by Olist. The project models five relational tables in SQLite, measures delivery reliability by state and seller, tracks monthly order volume, and quantifies how late deliveries affect customer review scores.

## Business Problem

In marketplace e-commerce, shipping promises directly shape customer trust and repeat purchases. Without isolating late-delivery rates across regions and sellers, operations teams only see platform-wide averages and cannot tell whether delays stem from carrier corridors, specific sellers, or peak-season bottlenecks.

This project answers four practical questions:

1. What share of delivered orders arrive after the estimated delivery date?
2. Which customer states experience the highest late-delivery rates?
3. Which sellers carry the highest late-delivery rates within each state (after excluding low-volume accounts)?
4. How much lower are customer review scores when an order arrives late?

## Dataset Overview

The repository includes five CSV files from the public **Brazilian E-Commerce Public Dataset by Olist**:

| Table | CSV File | Rows | Key Columns |
| :--- | :--- | ---: | :--- |
| `orders` | `olist_orders_dataset.csv` | `99,441` | `order_id`, `customer_id`, `order_status`, purchase/carrier/delivery/estimated timestamps |
| `order_items` | `olist_order_items_dataset.csv` | `112,650` | `order_id`, `order_item_id`, `product_id`, `seller_id`, `price`, `freight_value` |
| `customers` | `olist_customers_dataset.csv` | `99,441` | `customer_id`, `customer_unique_id`, `customer_city`, `customer_state` |
| `sellers` | `olist_sellers_dataset.csv` | `3,095` | `seller_id`, `seller_city`, `seller_state` |
| `order_reviews` | `olist_order_reviews_dataset.csv` | `99,224` | `review_id`, `order_id`, `review_score`, comment fields, timestamps |

- **Date range:** `2016-09-04` to `2018-10-17` (`25` active calendar months; `2016-11` has no orders).
- **Order status breakdown:** `96,478` delivered (`8` missing `order_delivered_customer_date`, leaving `96,470` with delivery timestamps), `1,107` shipped, `625` canceled, `609` unavailable, `314` invoiced, `301` processing, `5` created, `2` approved.
- **Line-item value:** `112,650` items spanning `98,666` unique orders (`9,803` multi-item orders); total item price `R$ 13,591,643.70` and freight `R$ 2,251,909.54`.

## Tools Used

- **SQLite 3** — relational schema modeling, foreign/primary keys, CTEs/subqueries, window functions (`RANK()`, `LAG()`), and analytical aggregation
- **Tableau Desktop** — packaged workbook (`e-commerce_delivery_performance_analysis.twbx`) with four worksheets and an executive dashboard

## Data Model & Workflow

```mermaid
erDiagram
    customers ||--o{ orders : places
    orders ||--o{ order_items : contains
    sellers ||--o{ order_items : fulfills
    orders ||--o{ order_reviews : receives

    customers {
        TEXT customer_id PK
        TEXT customer_unique_id
        TEXT customer_city
        TEXT customer_state
    }
    orders {
        TEXT order_id PK
        TEXT customer_id FK
        TEXT order_status
        TEXT order_purchase_timestamp
        TEXT order_delivered_customer_date
        TEXT order_estimated_delivery_date
    }
    order_items {
        TEXT order_id PK,FK
        INTEGER order_item_id PK
        TEXT seller_id FK
        REAL price
        REAL freight_value
    }
    sellers {
        TEXT seller_id PK
        TEXT seller_city
        TEXT seller_state
    }
    order_reviews {
        TEXT review_id
        TEXT order_id FK
        INTEGER review_score
    }
```

Workflow: `Olist CSVs` → `schema.sql` (SQLite 3 relational load) → `queries.sql` (KPIs, state/seller diagnostics, MoM trends, review-score impact) → `4 summarized CSV extracts` → `e-commerce_delivery_performance_analysis.twbx` (Tableau dashboard).

## Technical Implementation

- **Schema (`schema.sql`):** Defines all 5 tables with `PRIMARY KEY` constraints (including composite `(order_id, order_item_id)` verified unique across all `112,650` rows) and `FOREIGN KEY` references. Comments document that `order_reviews` has `547` orders with multiple reviews and `814` `review_id` values shared across different orders.
- **Queries (`queries.sql`):**
  1. Overall on-time vs. late delivery rate (explicitly filters `order_delivered_customer_date IS NOT NULL`, excluding the `8` delivered rows without delivery timestamps).
  2. Late-delivery rate by customer state (`HAVING Total_Delivered >= 30`; all `27` states qualify).
  3. **3a (Line-item grain, matching Tableau extract)** and **3b (Distinct-order grain, recommended KPI)** using `RANK() OVER (PARTITION BY s.seller_state ...)`, preventing multi-item orders from distorting seller rankings.
  4. Month-over-month order volume trend using `LAG()`.
  5. Average review score grouped by delivery status (`JOIN order_reviews`).
  6. Sensitivity check comparing timestamp vs. calendar-date late-delivery definitions.

## Key Findings

All figures below are verified directly against the 5 CSV files in SQLite 3.

### 1. Overall Delivery Reliability (`n = 96,470` delivered orders with timestamp)

| Delivery Definition | Late Orders | Late Rate | On-Time Orders | On-Time Rate | Late Avg. Review | On-Time Avg. Review |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Timestamp (`delivered > estimated`)** *(matches Tableau workbook)* | `7,826` | **`8.11%`** | `88,644` | `91.89%` | **`2.57`** (`7,700` reviews) | **`4.29`** (`88,653` reviews) |
| **Calendar date (`date(delivered) > date(estimated)`)** *(sensitivity check)* | `6,534` | `6.77%` | `89,936` | `93.23%` | `2.27` (`6,409` reviews) | `4.29` (`89,944` reviews) |

- Late orders average **1.72 stars lower** than on-time orders (`2.57` vs. `4.29`, a **40.1% drop**) under the timestamp definition used in the Tableau workbook.
- Under the stricter calendar-date check (excluding `1,292` orders delivered on the estimated day after `00:00:00`), late orders drop to `2.27` stars — a **2.02-star gap**.

### 2. Late-Delivery Rate by Customer State (`27` states, `>= 30` delivered orders)

- **Highest late-delivery rates:** Alagoas (`AL`, `23.93%`, `95/397`), Maranhão (`MA`, `19.67%`, `141/717`), Piauí (`PI`, `15.97%`, `76/476`), Ceará (`CE`, `15.32%`, `196/1,279`), and Sergipe (`SE`, `15.22%`, `51/335`).
- **Lowest late-delivery rates:** Rondônia (`RO`, `2.88%`, `7/243`), Acre (`AC`, `3.75%`, `3/80`), and Amazonas (`AM`, `4.14%`, `6/145`).

### 3. Worst-Performing Sellers per State (`>= 20` volume threshold; `16` states qualify)

Counting line items (`3a`, matching the bundled Tableau extract of `881` sellers) vs. distinct orders (`3b`, `804` sellers) changes the top-flagged seller in São Paulo (`SP`):

- **Line-item basis (`3a`):** `SP` → `2709af9587499e95e803a6498a5a56e9` (`23/46` items, `50.00%`); `PR` → `54965bbe3e4f07ae045b90b0b8541f52` (`26/81`, `32.10%`); `SC` → `7f152321c60a266edc53af1925ef96c1` (`6/20`, `30.00%`); `MG` → `2a1348e9addc1af5aaa619b1a3679d6b` (`15/51`, `29.41%`).
- **Distinct-order basis (`3b`):** `SP` ties between `f76a3b1349b6df1ee875d1f3fa4340f0` and `821fb029fc6e495ca4f08a5a56e9` (`9/24` orders each, **`37.50%`**); `PR` → `54965bbe3e4f07ae045b90b0b8541f52` (`22/73`, `30.14%`); `SC` → `7f152321c60a266edc53af1925ef96c1` (`6/20`, `30.00%`); `MG` → `2a1348e9addc1af5aaa619b1a3679d6b` (`13/48`, `27.08%`).

### 4. Monthly Order Volume Trend

- Order volume grew rapidly through 2017, peaking in **November 2017 (`7,544` orders, `+62.90%` MoM)** (Black Friday period), and stayed between **`6,167` and `7,269` orders/month** from January through August 2018 (`6,512` orders in August).
- Months `2016-09` (`4`), `2016-10` (`324`), `2016-12` (`1`), `2018-09` (`16`), and `2018-10` (`4`) are sparse/partial tail months, and `2016-11` has zero records.

## Recommendations

- **Prioritize Northeast logistics lanes:** `AL`, `MA`, `PI`, `CE`, and `SE` all exceed a `15%` late rate (nearly `2x–3x` the platform average). Audit carrier handoff lead times and regional hub transit SLAs in those five states first.
- **Evaluate sellers on distinct-order reliability:** Use distinct-order late rates (`Query 3b`) rather than line-item counts in seller scorecards so multi-item baskets do not skew SLA enforcement.
- **Separate seller delay from carrier delay:** Before penalizing sellers, split `order_delivered_carrier_date - shipping_limit_date` (seller handoff) from `order_delivered_customer_date - order_delivered_carrier_date` (carrier transit).
- **Tighten estimated delivery dates at peak:** Align promise windows around peak demand spikes like November (`7,544` orders) to protect review scores.

## Visualizations

> *Note:* The embedded thumbnails inside `e-commerce_delivery_performance_analysis.twbx` are cropped `384×384` previews, so the charts below are rendered directly from the four verified CSV extracts bundled inside the `.twbx` (no altered data). To add full Tableau Desktop UI screenshots, export `Dashboard 1` from Tableau Desktop and save it to `images/`.

| Delivery Status vs. Review Score | Top 15 Sellers by Late Rate (TWBX Extract) |
| :---: | :---: |
| ![Delivery Status vs Review Score](images/01_delivery_vs_review_score.png) | ![Top 15 Sellers by Late Rate](images/04_seller_late_rate_leaderboard.png) |

![Late Delivery Rate by Customer State](images/02_late_delivery_by_state.png)

![Monthly Order Volume Trend](images/03_monthly_order_volume.png)

## Tableau Workbook Contents

The packaged workbook `e-commerce_delivery_performance_analysis.twbx` embeds four summarized CSV extracts (`tableau_delivery_vs_review_score.csv`, `tableau_late_delivery_by_state.csv`, `tableau_seller_performance.csv`, `tableau_monthly_order_trend.csv`) and contains:

- Worksheet: `Delivery Status vs Customer Satisfaction`
- Worksheet: `Late Delivery Rate by State`
- Worksheet: `Monthly Order Volume Trend`
- Worksheet: `Seller Late-Delivery Leaderboard`
- Dashboard: `Dashboard 1`

Open it directly in Tableau Desktop or Tableau Public (free). No Tableau Public hosted URL or full-resolution Tableau UI screenshot is committed yet.

## Repository Structure

```text
ecommerce-delivery-performance-analysis/
├── README.md
├── LICENSE
├── .gitignore
├── schema.sql                                 # 5-table SQLite schema with PK/FK constraints
├── queries.sql                                # Analytical SQL queries (1-6, incl. sensitivity checks)
├── e-commerce_delivery_performance_analysis.twbx  # Tableau packaged workbook with embedded extracts
├── images/                                    # Analytical charts rendered from TWBX CSV extracts
│   ├── 01_delivery_vs_review_score.png
│   ├── 02_late_delivery_by_state.png
│   ├── 03_monthly_order_volume.png
│   └── 04_seller_late_rate_leaderboard.png
├── olist_customers_dataset.csv
├── olist_order_items_dataset.csv
├── olist_order_reviews_dataset.csv
├── olist_orders_dataset.csv
└── olist_sellers_dataset.csv
```

## How to Reproduce

Using Python 3 and the standard-library `sqlite3` module (no external packages required):

```bash
git clone https://github.com/gitanshgarg25/ecommerce-delivery-performance-analysis.git
cd ecommerce-delivery-performance-analysis

python3 - <<'EOF'
import csv, sqlite3

conn = sqlite3.connect("olist.db")
cur = conn.cursor()
cur.execute("PRAGMA foreign_keys = ON;")
cur.executescript(open("schema.sql", encoding="utf-8").read())

for table, filename in [
    ("customers", "olist_customers_dataset.csv"),
    ("sellers", "olist_sellers_dataset.csv"),
    ("orders", "olist_orders_dataset.csv"),
    ("order_items", "olist_order_items_dataset.csv"),
    ("order_reviews", "olist_order_reviews_dataset.csv"),
]:
    with open(filename, newline="", encoding="utf-8") as f:
        reader = csv.reader(f)
        header = next(reader)
        rows = [[None if v == "" else v for v in row] for row in reader]
    cur.executemany(
        f"INSERT INTO {table} ({','.join(header)}) VALUES ({','.join(['?'] * len(header))})",
        rows,
    )

conn.commit()
print("Loaded olist.db successfully.")
EOF

sqlite3 -header -column olist.db < queries.sql
```

## Limitations & Notes

- **Midnight estimated-delivery timestamp:** All `order_estimated_delivery_date` values carry `00:00:00`. Direct timestamp comparison counts `1,292` same-day deliveries as late (`8.11%` vs. `6.77%` on calendar dates). Both results are shown in `queries.sql` and above.
- **Line-item vs. order grain in Tableau seller extract:** `tableau_seller_performance.csv` inside the `.twbx` uses `order_items` row counts (`881` sellers with `>= 20` items). `Query 3b` provides the distinct-order alternative (`804` sellers).
- **Duplicate datasource in workbook XML:** `e-commerce_delivery_performance_analysis.twbx` contains a duplicate connection reference (`tableau_delivery_vs_review_score (2)`), which does not change the displayed values (`2.57` vs. `4.29`) but can be cleaned up in Tableau Desktop.
- **Missing product/category and payment tables:** Only 5 of the 9 Olist tables are included, so category-level delay analysis and carrier-vs-seller handoff splits are natural next extensions.
- **Source attribution:** Dataset from Olist (Brazilian E-Commerce Public Dataset, `2016–2018`, CC BY-NC-SA 4.0 on Kaggle).

## License

MIT License — see [LICENSE](LICENSE).
