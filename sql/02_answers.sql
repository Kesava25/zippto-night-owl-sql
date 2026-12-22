USE zippto;
-- Q1
SELECT COUNT(*) q1_delivered FROM fact_orders;
-- Q2
SELECT city q2_city,SUM(gmv-refund_gmv) net_gmv FROM fact_orders WHERE since_launch GROUP BY city ORDER BY 2 DESC;
-- Q3
SELECT ROUND(100*AVG(is_night),2) q3_night_share FROM fact_orders WHERE since_launch;
-- Q4 Q5 Q6 Q9
SELECT is_night,COUNT(*) orders,ROUND(AVG(gmv),2) q4_aov,ROUND(100*AVG(on_time),2) q5_on_time,
 ROUND((SUM(net_revenue-rider_cost-packaging_cost) -
 is_night * 56 * 2300 * (SELECT COUNT(*) FROM stores WHERE night_enabled='True'))/COUNT(*),2) q6_cm_per_order,
 ROUND(100*SUM(refund_gmv)/SUM(gmv),2) q9_refund_rate
FROM fact_orders WHERE since_launch GROUP BY is_night;
-- Q6 check: store-nights with no orders
SELECT (SELECT COUNT(*) FROM stores WHERE night_enabled='True')*56-COUNT(DISTINCT store_id,order_date) empty_store_nights FROM fact_orders WHERE since_launch AND is_night;
-- Q7
SELECT f.city q7_city,ROUND((SUM(net_revenue-rider_cost-packaging_cost)-56*2300*s.enabled)/COUNT(*),2) night_cm_per_order
FROM fact_orders f JOIN (SELECT city, COUNT(*) enabled FROM stores WHERE night_enabled='True' GROUP BY city) s ON s.city=f.city
WHERE since_launch AND is_night GROUP BY f.city,s.enabled ORDER BY 2 LIMIT 1;
-- Q8
SELECT ROUND(100*AVG(n>=2),2) q8_repeat FROM (SELECT customer_id,COUNT(*) n FROM fact_orders WHERE since_launch AND is_night GROUP BY 1) t;
-- Q10
SELECT COUNT(*)-COUNT(DISTINCT order_id,status) q10_duplicates FROM raw_orders;
-- Q11
SELECT COUNT(*) q11_utc_rows FROM raw_orders WHERE created_at LIKE '%Z';
-- Q12
WITH n AS (SELECT experiment_group g,COUNT(*) orders FROM fact_orders WHERE since_launch AND is_night GROUP BY 1),
u AS (SELECT experiment_group g,COUNT(*) users FROM experiment GROUP BY 1),
r AS (SELECT g,orders/users per_user FROM n JOIN u USING(g))
SELECT t.per_user q12_free,c.per_user q12_control,ROUND(100*(t.per_user/c.per_user-1),2) lift_pct
FROM r t JOIN r c ON t.g='free_delivery' AND c.g='control';
-- M2 unit economics, city x hour band, since launch
SELECT city,hour_band,COUNT(*) orders,ROUND(AVG(gmv),1) gmv,ROUND(AVG(discount),1) disc,ROUND(AVG(net_revenue),1) net_rev,
 ROUND(AVG(rider_cost),1) rider,ROUND(AVG(packaging_cost),1) pack,ROUND(AVG(store_cost),1) store,ROUND(AVG(cm),2) cm
FROM fact_orders WHERE since_launch GROUP BY city,hour_band ORDER BY city,hour_band;
-- M1 audit counts
SELECT COUNT(*) raw_rows,SUM(is_test='True') test_rows,SUM(status='REFUNDED') refund_rows,SUM(status='CANCELLED') cancelled_rows FROM raw_orders;
SELECT COUNT(*) after_dedup,SUM(is_test) test_after_dedup,SUM(status='CANCELLED' AND NOT is_test) cancelled_clean,
 SUM(status='REFUNDED' AND NOT is_test) refund_clean FROM dedup;
SELECT COUNT(*) city_variant_rows FROM raw_orders r JOIN city_map m ON m.raw=LOWER(TRIM(r.city)) WHERE BINARY r.city<>BINARY m.city;
