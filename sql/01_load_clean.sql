-- MySQL 8. Run from repo root: mysql --local-infile=1 -u root -p < sql/01_load_clean.sql
CREATE DATABASE zippto; USE zippto;
CREATE TABLE raw_orders(order_id VARCHAR(16),customer_id VARCHAR(16),store_id VARCHAR(8),rider_id VARCHAR(10),
 city VARCHAR(20),created_at VARCHAR(25),source_system VARCHAR(12),status VARCHAR(12),gmv DECIMAL(10,2),
 discount DECIMAL(10,2),delivery_fee DECIMAL(10,2),promo_code VARCHAR(12),promised_minutes INT,
 delivered_minutes VARCHAR(10),is_test VARCHAR(6));
CREATE TABLE stores(store_id VARCHAR(8) PRIMARY KEY,city VARCHAR(20),night_enabled VARCHAR(6));
CREATE TABLE experiment(customer_id VARCHAR(16) PRIMARY KEY,experiment_group VARCHAR(16),assigned_at DATE);
CREATE TABLE rider_cost(hr INT PRIMARY KEY,cost DECIMAL(6,2));
LOAD DATA LOCAL INFILE 'data/raw/orders.csv' INTO TABLE raw_orders FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/raw/stores.csv' INTO TABLE stores FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/raw/experiment_assignment.csv' INTO TABLE experiment FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/raw/cost_rider_by_hour.csv' INTO TABLE rider_cost FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
UPDATE stores SET night_enabled=TRIM(TRAILING '\r' FROM night_enabled);
UPDATE raw_orders SET is_test=TRIM(TRAILING '\r' FROM is_test);
CREATE TABLE city_map(raw VARCHAR(20) PRIMARY KEY,city VARCHAR(20));
INSERT INTO city_map VALUES('bengaluru','Bengaluru'),('bangalore','Bengaluru'),('blr','Bengaluru'),('mumbai','Mumbai'),('bombay','Mumbai'),
('gurugram','Gurugram'),('gurgaon','Gurugram'),('hyderabad','Hyderabad'),('hyd','Hyderabad');

-- one row per (order_id,status); legacy_pos stamps are UTC (+05:30 to get IST)
CREATE TABLE dedup AS
SELECT order_id,customer_id,store_id,rider_id,m.city,status,gmv,discount,delivery_fee,NULLIF(promo_code,'') promo_code,
 promised_minutes,CAST(NULLIF(delivered_minutes,'') AS DECIMAL(6,1)) delivered_minutes,UPPER(is_test)='TRUE' is_test,
 CASE WHEN source_system='legacy_pos'
      THEN STR_TO_DATE(created_at,'%Y-%m-%dT%H:%i:%sZ') + INTERVAL 330 MINUTE
      ELSE STR_TO_DATE(created_at,'%Y-%m-%d %H:%i:%s') END AS ist
FROM (SELECT r.*,ROW_NUMBER() OVER(PARTITION BY order_id,status ORDER BY source_system) rn FROM raw_orders r) r
JOIN city_map m ON m.raw=LOWER(TRIM(r.city)) WHERE rn=1;

-- refunds are attributed to the ORIGINAL order (they are stamped 6 h later)
CREATE TABLE refunds AS SELECT LEFT(order_id,CHAR_LENGTH(order_id)-2) order_id,SUM(-gmv) refund_gmv
FROM dedup WHERE status='REFUNDED' AND NOT is_test GROUP BY 1;
ALTER TABLE refunds ADD PRIMARY KEY(order_id);

-- grain: one delivered, non-test order
CREATE TABLE fact_orders AS
WITH b AS (SELECT d.*,HOUR(ist) hr,HOUR(ist)<4 is_night,ist>='2026-09-28' since_launch,DATE(ist) order_date
           FROM dedup d WHERE status='DELIVERED' AND NOT is_test)
SELECT b.order_id,b.customer_id,b.store_id,b.city,b.ist,b.order_date,
 DATE_SUB(b.order_date,INTERVAL WEEKDAY(b.order_date) DAY) week_start,b.hr,
 CASE WHEN b.hr<4 THEN '1 Night 00-04' WHEN b.hr<10 THEN '2 Morning 04-10' WHEN b.hr<16 THEN '3 Midday 10-16'
      WHEN b.hr<22 THEN '4 Evening 16-22' ELSE '5 Late 22-24' END hour_band,
 b.is_night,b.since_launch,e.experiment_group,b.gmv,b.discount,b.delivery_fee,COALESCE(f.refund_gmv,0) refund_gmv,
 b.delivered_minutes<=b.promised_minutes on_time,
 CAST(0.22*(b.gmv-b.discount)+b.delivery_fee AS DECIMAL(14,6)) net_revenue, rc.cost rider_cost, 7.00 packaging_cost,
 CAST(CASE WHEN b.since_launch AND b.is_night AND s.night_enabled='True'
      THEN 2300/COUNT(*) OVER(PARTITION BY b.store_id,b.order_date,b.is_night) ELSE 0 END AS DECIMAL(14,6)) store_cost
FROM b JOIN rider_cost rc ON rc.hr=b.hr JOIN stores s USING(store_id)
LEFT JOIN refunds f USING(order_id) LEFT JOIN experiment e USING(customer_id);
ALTER TABLE fact_orders ADD cm DECIMAL(14,6), ADD PRIMARY KEY(order_id), ADD KEY(since_launch,is_night,city);
UPDATE fact_orders SET cm=net_revenue-rider_cost-packaging_cost-store_cost;
