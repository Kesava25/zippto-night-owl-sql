USE zippto;

-- Q1. How many delivered orders are there after cleaning (all 16 weeks)?
SELECT COUNT(*) AS delivered_orders FROM fact_orders;

-- Q2. Net GMV (GMV minus refunds) by city since launch, ranked
SELECT RANK() OVER(ORDER BY SUM(gmv-refund_gmv) DESC) AS city_rank, city, SUM(gmv-refund_gmv) AS net_gmv
FROM fact_orders WHERE since_launch
GROUP BY city ORDER BY city_rank;

-- Q3. Share of orders since launch that are night orders (%)
SELECT ROUND(100*AVG(is_night),2) AS night_share_pct
FROM fact_orders WHERE since_launch;

-- Q4. Average order value (GMV), night and day, since launch
SELECT CASE WHEN is_night THEN 'night' ELSE 'day' END AS period, ROUND(AVG(gmv),2) AS aov
FROM fact_orders WHERE since_launch
GROUP BY is_night ORDER BY is_night DESC;

-- Q5. On-time %, night and day, since launch
SELECT CASE WHEN is_night THEN 'night' ELSE 'day' END AS period, ROUND(100*AVG(on_time),2) AS on_time_pct
FROM fact_orders WHERE since_launch
GROUP BY is_night ORDER BY is_night DESC;

-- Q6. Contribution margin per order, night and day, since launch
SELECT IF(is_night,'night','day') AS period,
 ROUND((SUM(net_revenue-rider_cost-packaging_cost)
 - is_night * 56 * 2300 * (SELECT COUNT(*) FROM stores WHERE night_enabled='True'))
 / COUNT(*),2) AS cm_per_order
FROM fact_orders WHERE since_launch
GROUP BY is_night ORDER BY is_night DESC;

-- Q7. City with the most negative contribution margin per night order
SELECT f.city q7_city,ROUND((SUM(net_revenue-rider_cost-packaging_cost)-56*2300*s.enabled)/COUNT(*),2) night_cm_per_order
FROM fact_orders f JOIN (SELECT city, COUNT(*) enabled FROM stores WHERE night_enabled='True' GROUP BY city) s ON s.city=f.city
WHERE since_launch AND is_night GROUP BY f.city,s.enabled ORDER BY 2 LIMIT 1;

-- Q8. Night repeat rate (%)
SELECT ROUND(100*AVG(n>=2),2) AS night_repeat_pct
FROM (SELECT customer_id, COUNT(*) AS n FROM fact_orders WHERE since_launch AND is_night GROUP BY customer_id) t;

-- Q9. Refund rate (refunded GMV as % of GMV), night and day
SELECT CASE WHEN is_night THEN 'night' ELSE 'day' END AS period, ROUND(100*SUM(refund_gmv)/SUM(gmv),2) AS refund_rate_pct
FROM fact_orders WHERE since_launch
GROUP BY is_night ORDER BY is_night DESC;

-- Q10. How many duplicate order rows did you remove?
SELECT COUNT(*) - COUNT(DISTINCT order_id, status) AS duplicate_rows FROM raw_orders;

-- Q11. How many raw rows have timestamps in UTC?
SELECT COUNT(*) AS utc_rows FROM raw_orders WHERE created_at LIKE '%Z';

-- Q12. Experiment: night orders per assigned user, free delivery vs control, and % lift
WITH n AS (SELECT experiment_group AS g, COUNT(*) AS orders FROM fact_orders
           WHERE since_launch AND is_night GROUP BY experiment_group),
     u AS (SELECT experiment_group AS g, COUNT(*) AS users FROM experiment GROUP BY experiment_group),
     r AS (SELECT g, CAST(orders AS DECIMAL(18,8))/users AS per_user FROM n JOIN u USING (g))
SELECT ROUND(t.per_user,4) AS free_delivery, ROUND(c.per_user,4) AS control, ROUND(100*(t.per_user/c.per_user-1),2) AS lift_pct
FROM r t JOIN r c ON t.g='free_delivery' AND c.g='control';
