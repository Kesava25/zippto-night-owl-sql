USE zippto;
-- M2 unit economics, city x hour band, since launch
SELECT city,hour_band,COUNT(*) orders,ROUND(AVG(gmv),1) gmv,ROUND(AVG(discount),1) disc,ROUND(AVG(net_revenue),1) net_rev,
 ROUND(AVG(rider_cost),1) rider,ROUND(AVG(packaging_cost),1) pack,ROUND(AVG(store_cost),1) store,ROUND(AVG(cm),2) cm
FROM fact_orders WHERE since_launch GROUP BY city,hour_band ORDER BY city,hour_band;
-- M1 audit counts
SELECT COUNT(*) raw_rows,SUM(is_test='True') test_rows,SUM(status='REFUNDED') refund_rows,SUM(status='CANCELLED') cancelled_rows FROM raw_orders;
SELECT COUNT(*) after_dedup,SUM(is_test) test_after_dedup,SUM(status='CANCELLED' AND NOT is_test) cancelled_clean,
 SUM(status='REFUNDED' AND NOT is_test) refund_clean FROM dedup;
SELECT COUNT(*) city_variant_rows FROM raw_orders r JOIN city_map m ON m.raw=LOWER(TRIM(r.city)) WHERE BINARY r.city<>BINARY m.city;

-- Integrity checks before interpreting the results
SELECT COUNT(*) AS unmapped_city_rows FROM raw_orders r
LEFT JOIN city_map m ON LOWER(TRIM(r.city))=m.raw WHERE m.city IS NULL;
SELECT COUNT(*) AS refunds_without_delivery FROM refunds r
LEFT JOIN fact_orders f USING(order_id) WHERE f.order_id IS NULL;
SELECT COUNT(*) AS missing_assignment FROM fact_orders WHERE experiment_group IS NULL;

-- Build every enabled store x date combination, preserving zero-order nights.
WITH RECURSIVE nights AS (
 SELECT DATE('2026-09-28') AS dt
 UNION ALL SELECT dt + INTERVAL 1 DAY FROM nights WHERE dt < '2026-11-22'
), volumes AS (
 SELECT store_id,order_date,COUNT(*) AS orders,
 SUM(net_revenue-rider_cost-packaging_cost) AS variable_cm
 FROM fact_orders WHERE since_launch AND is_night GROUP BY store_id,order_date
)
SELECT s.city, COUNT(*) AS store_nights, SUM(v.orders IS NULL) AS empty_nights,
 SUM(COALESCE(v.orders,0)) AS orders, 2300*COUNT(*) AS fixed_cost,
 ROUND(SUM(COALESCE(v.variable_cm,0)-2300),2) AS total_cm
FROM stores s CROSS JOIN nights n LEFT JOIN volumes v
 ON v.store_id=s.store_id AND v.order_date=n.dt
WHERE s.night_enabled='True' GROUP BY s.city;
