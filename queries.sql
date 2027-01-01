-- =========================================================
-- E-Commerce Order & Delivery Performance Analysis
-- Core Analytical Queries (SQLite 3)
-- Source: Brazilian E-Commerce Public Dataset by Olist
-- Schema: see schema.sql
--
-- Note on late-delivery definition:
-- order_estimated_delivery_date is stored at midnight (00:00:00) for all rows.
-- Queries 1, 2, 3a, and 5 use direct timestamp comparison (>), which matches
-- the bundled Tableau workbook extracts (8.11% late; 2.57 vs 4.29 review score).
-- Query 6 compares calendar dates instead (date(...) > date(...)), which
-- excludes 1,292 orders delivered on the estimated date after 00:00:00.
-- =========================================================


-- 1. ON-TIME VS. LATE DELIVERY RATE (OVERALL)
-- Baseline operational KPI across delivered orders with a recorded delivery timestamp.
-- Excludes 8 delivered orders where order_delivered_customer_date IS NULL.
SELECT
    CASE
        WHEN order_delivered_customer_date > order_estimated_delivery_date THEN 'Late'
        ELSE 'On-Time'
    END AS Delivery_Status,
    COUNT(*) AS Order_Count,
    ROUND(
        100.0 * COUNT(*) / (
            SELECT COUNT(*)
            FROM orders
            WHERE order_status = 'delivered'
              AND order_delivered_customer_date IS NOT NULL
        ),
        2
    ) AS Pct_Of_Delivered
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
GROUP BY Delivery_Status;


-- 2. LATE DELIVERY RATE BY CUSTOMER STATE
-- Surfaces regional markets with the weakest delivery reliability.
-- All 27 Brazilian states pass the HAVING >= 30 threshold (smallest: RR with 41).
SELECT
    c.customer_state,
    COUNT(*) AS Total_Delivered,
    SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1 ELSE 0 END) AS Late_Orders,
    ROUND(
        100.0 * SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1 ELSE 0 END) / COUNT(*),
        2
    ) AS Late_Rate_Pct
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
HAVING Total_Delivered >= 30
ORDER BY Late_Rate_Pct DESC;


-- 3a. WORST-PERFORMING SELLER PER STATE (LINE-ITEM GRAIN — MATCHES TABLEAU EXTRACT)
-- Uses order_items grain (112,650 rows across 98,666 orders), matching the 881-seller
-- extract bundled inside e-commerce_delivery_performance_analysis.twbx.
SELECT seller_state, seller_id, Total_Items, Late_Items, Late_Rate_Pct, Rank_In_State
FROM (
    SELECT
        s.seller_state,
        s.seller_id,
        COUNT(*) AS Total_Items,
        SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1 ELSE 0 END) AS Late_Items,
        ROUND(
            100.0 * SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1 ELSE 0 END) / COUNT(*),
            2
        ) AS Late_Rate_Pct,
        RANK() OVER (
            PARTITION BY s.seller_state
            ORDER BY 1.0 * SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1 ELSE 0 END) / COUNT(*) DESC
        ) AS Rank_In_State
    FROM order_items oi
    JOIN sellers s ON oi.seller_id = s.seller_id
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY s.seller_state, s.seller_id
    HAVING Total_Items >= 20
)
WHERE Rank_In_State = 1
ORDER BY Late_Rate_Pct DESC;


-- 3b. WORST-PERFORMING SELLER PER STATE (DISTINCT-ORDER GRAIN — RECOMMENDED KPI)
-- Avoids multi-item order inflation (9,803 orders contain 2+ items).
-- 804 sellers qualify at >= 20 distinct delivered orders; e.g., SP top seller shifts
-- from 2709af9587... (50.0% item-level) to a tie between f76a3b1349... and
-- 821fb029fc... (37.5%, 9/24 distinct orders).
SELECT seller_state, seller_id, Total_Orders, Late_Orders, Late_Rate_Pct, Rank_In_State
FROM (
    SELECT
        s.seller_state,
        s.seller_id,
        COUNT(DISTINCT o.order_id) AS Total_Orders,
        COUNT(DISTINCT CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN o.order_id END) AS Late_Orders,
        ROUND(
            100.0 * COUNT(DISTINCT CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN o.order_id END)
            / COUNT(DISTINCT o.order_id),
            2
        ) AS Late_Rate_Pct,
        RANK() OVER (
            PARTITION BY s.seller_state
            ORDER BY 1.0 * COUNT(DISTINCT CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN o.order_id END)
                     / COUNT(DISTINCT o.order_id) DESC
        ) AS Rank_In_State
    FROM order_items oi
    JOIN sellers s ON oi.seller_id = s.seller_id
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY s.seller_state, s.seller_id
    HAVING Total_Orders >= 20
)
WHERE Rank_In_State = 1
ORDER BY Late_Rate_Pct DESC;


-- 4. MONTH-OVER-MONTH ORDER VOLUME TREND (WINDOW FUNCTION: LAG)
-- Note: 2016-11 has zero orders in the source dataset, so LAG() for 2016-12
-- compares against 2016-10. Months 2016-09, 2016-12, 2018-09, and 2018-10 are
-- sparse/partial tail months.
SELECT
    strftime('%Y-%m', order_purchase_timestamp) AS Month,
    COUNT(*) AS Order_Volume,
    ROUND(
        100.0 * (COUNT(*) - LAG(COUNT(*)) OVER (ORDER BY strftime('%Y-%m', order_purchase_timestamp)))
        / LAG(COUNT(*)) OVER (ORDER BY strftime('%Y-%m', order_purchase_timestamp)),
        2
    ) AS MoM_Growth_Pct
FROM orders
GROUP BY Month
ORDER BY Month;


-- 5. DELIVERY STATUS VS. AVERAGE REVIEW SCORE
-- Quantifies the satisfaction drop associated with late deliveries.
-- Note: JOIN is at review row level (547 delivered orders have multiple reviews).
SELECT
    CASE
        WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 'Late'
        ELSE 'On-Time'
    END AS Delivery_Status,
    COUNT(*) AS Review_Count,
    ROUND(AVG(r.review_score), 2) AS Avg_Review_Score
FROM orders o
JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY Delivery_Status;


-- 6. SENSITIVITY CHECK: CALENDAR-DATE VS. TIMESTAMP LATE DEFINITION
-- Because order_estimated_delivery_date is stored at 00:00:00, direct timestamp
-- comparison treats 1,292 same-day deliveries as late. Comparing dates only
-- yields a 6.77% late rate (6,534 late) and a 2.27 vs. 4.29 review score gap.
SELECT
    CASE
        WHEN date(order_delivered_customer_date) > date(order_estimated_delivery_date) THEN 'Late (after estimated date)'
        ELSE 'On-Time (on or before estimated date)'
    END AS Delivery_Status_Date_Only,
    COUNT(*) AS Order_Count,
    ROUND(
        100.0 * COUNT(*) / (
            SELECT COUNT(*)
            FROM orders
            WHERE order_status = 'delivered'
              AND order_delivered_customer_date IS NOT NULL
        ),
        2
    ) AS Pct_Of_Delivered
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
GROUP BY Delivery_Status_Date_Only;
