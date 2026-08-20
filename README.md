# E-Commerce Order & Delivery Performance Analysis (SQL + Tableau)

End-to-end SQL analysis of 99,000+ orders from the Brazilian E-Commerce Public Dataset (Olist), focused on delivery reliability, seller performance, and the business impact of late deliveries on customer satisfaction.

## Data Model

Five relational tables loaded into SQLite — schema defined in [`schema.sql`](./schema.sql):

- `orders` — order status and timestamps (purchase, approval, carrier handoff, delivery, estimated delivery)
- `order_items` — line-item price, freight value, and seller per order
- `customers` — customer location (state, city)
- `sellers` — seller location (state, city)
- `order_reviews` — customer review scores and text

## Key Analysis (full commented queries in [`queries.sql`](./queries.sql))

1. **On-time vs. late delivery rate** — 8.1% of delivered orders arrived after the estimated delivery date
2. **Late delivery rate by customer state** — surfaces the states with the weakest delivery reliability (window: `HAVING` threshold to exclude low-volume states)
3. **Worst-performing seller per state** (`RANK() OVER (PARTITION BY ...)`) — targets root-cause review at the seller level
4. **Month-over-month order volume trend** (`LAG() OVER (...)`) — tracks platform growth
5. **Delivery status vs. average review score** — the headline finding: **late orders average a 2.57 review score vs. 4.29 for on-time orders**, a direct, quantified link between delivery performance and customer satisfaction

## Tools used
SQLite (data modeling, query development), Tableau (visualization layer — heatmap of late-delivery rate by state, seller performance leaderboard, monthly order trend)

## Source
Brazilian E-Commerce Public Dataset by Olist (public dataset, ~100K orders, 2016–2018)
