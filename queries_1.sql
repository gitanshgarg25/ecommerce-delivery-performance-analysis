-- =========================================================
-- E-Commerce Order & Delivery Performance Analysis
-- Core Analytical Queries
-- Source: Brazilian E-Commerce Public Dataset by Olist
-- Schema: see schema.sql
-- =========================================================

-- 1. ON-TIME VS LATE DELIVERY RATE (OVERALL)
-- Baseline operational KPI: what % of delivered orders arrived
-- after the estimated delivery date shown to the customer.
SELECT
    CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
         THEN 'Late' ELSE 'On-Time' END AS Delivery_Status,
    COUNT(*) AS Order_Count,
    ROUND(100.0 * COUNT(*) /
          (SELECT COUNT(*) FROM orders WHERE order_status = 'delivered'), 2) AS Pct_Of_Delivered
FROM orders
WHERE order_status = 'delivered'
GROUP BY Delivery_Status;


-- 2. LATE DELIVERY RATE BY CUSTOMER STATE
-- Identifies which regional markets have the worst delivery
-- reliability — a direct input to logistics/SLA improvement planning.
SELECT c.customer_state,
       COUNT(*) AS Total_Delivered,
       SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                THEN 1 ELSE 0 END) AS Late_Orders,
       ROUND(100.0 * SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                              THEN 1 ELSE 0 END) / COUNT(*), 2) AS Late_Rate_Pct
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
HAVING Total_Delivered >= 30          -- exclude states with too few orders to be meaningful
ORDER BY Late_Rate_Pct DESC;


-- 3. WORST-PERFORMING SELLER PER STATE (WINDOW FUNCTION: RANK)
-- Surfaces the seller with the highest late-delivery rate in each
-- state — used to target root-cause investigation and seller scorecards.
SELECT seller_state, seller_id, Total_Orders, Late_Orders, Late_Rate_Pct, Rank_In_State
FROM (
    SELECT s.seller_state,
           s.seller_id,
           COUNT(*) AS Total_Orders,
           SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                    THEN 1 ELSE 0 END) AS Late_Orders,
           ROUND(100.0 * SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                                  THEN 1 ELSE 0 END) / COUNT(*), 2) AS Late_Rate_Pct,
           RANK() OVER (PARTITION BY s.seller_state ORDER BY
                1.0 * SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                              THEN 1 ELSE 0 END) / COUNT(*) DESC) AS Rank_In_State
    FROM order_items oi
    JOIN sellers s ON oi.seller_id = s.seller_id
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY s.seller_state, s.seller_id
    HAVING Total_Orders >= 20          -- exclude sellers with too few orders to be meaningful
)
WHERE Rank_In_State = 1
ORDER BY Late_Rate_Pct DESC;


-- 4. MONTH-OVER-MONTH ORDER VOLUME TREND (WINDOW FUNCTION: LAG)
-- Tracks overall platform growth month to month.
SELECT strftime('%Y-%m', order_purchase_timestamp) AS Month,
       COUNT(*) AS Order_Volume,
       ROUND(100.0 * (COUNT(*) - LAG(COUNT(*)) OVER (ORDER BY strftime('%Y-%m', order_purchase_timestamp)))
             / LAG(COUNT(*)) OVER (ORDER BY strftime('%Y-%m', order_purchase_timestamp)), 2) AS MoM_Growth_Pct
FROM orders
GROUP BY Month
ORDER BY Month;


-- 5. DELIVERY STATUS VS. AVERAGE REVIEW SCORE (ROOT-CAUSE ANALYSIS)
-- Quantifies the business impact of late delivery on customer
-- satisfaction — the headline insight of this project.
SELECT
    CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
         THEN 'Late' ELSE 'On-Time' END AS Delivery_Status,
    COUNT(*) AS Review_Count,
    ROUND(AVG(r.review_score), 2) AS Avg_Review_Score
FROM orders o
JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered' AND o.order_delivered_customer_date IS NOT NULL
GROUP BY Delivery_Status;
