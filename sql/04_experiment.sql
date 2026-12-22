USE zippto;
-- One row per assigned user. Keep customers with no deliveries.
CREATE TEMPORARY TABLE user_outcomes AS
SELECT a.customer_id,a.experiment_group,
 COUNT(CASE WHEN NOT f.since_launch THEN 1 END) AS pre_orders,
 COUNT(CASE WHEN f.since_launch AND f.is_night THEN 1 END) AS nights,
 COUNT(CASE WHEN f.since_launch AND NOT f.is_night THEN 1 END) AS days,
 SUM(IF(f.since_launch AND f.is_night,f.gmv,0)) AS night_gmv,
 SUM(IF(f.since_launch AND f.is_night,f.net_revenue-f.rider_cost-f.packaging_cost,0)) AS night_variable,
 SUM(IF(f.since_launch,f.net_revenue-f.rider_cost-f.packaging_cost,0)) AS all_variable
FROM experiment a LEFT JOIN fact_orders f USING(customer_id)
GROUP BY a.customer_id,a.experiment_group;

SELECT experiment_group,COUNT(*) AS assigned,AVG(pre_orders) AS prior_orders_per_user,
 AVG(nights>0) AS conversion,AVG(nights) AS night_frequency,
 SUM(night_gmv)/NULLIF(SUM(nights),0) AS night_aov,
 AVG(night_variable) AS night_variable_per_user,AVG(all_variable) AS total_variable_per_user,
 AVG(days) AS day_frequency
FROM user_outcomes GROUP BY experiment_group;

-- Weekly frequency and lift, with the same assignment denominator every week.
WITH arms AS (
 SELECT experiment_group,COUNT(*) AS assigned FROM experiment GROUP BY experiment_group
), weekly AS (
 SELECT f.week_start,f.experiment_group,COUNT(*)*1.00000000/a.assigned AS frequency
 FROM fact_orders f JOIN arms a USING(experiment_group)
 WHERE f.since_launch AND f.is_night
 GROUP BY f.week_start,f.experiment_group,a.assigned
), pivoted AS (
 SELECT week_start,MAX(IF(experiment_group='free_delivery',frequency,NULL)) AS free_rate,
 MAX(IF(experiment_group='control',frequency,NULL)) AS control_rate
 FROM weekly GROUP BY week_start
)
SELECT *,ROUND(100*(free_rate/NULLIF(control_rate,0)-1),2) AS lift_pct
FROM pivoted ORDER BY week_start;

-- Descriptive comparison. Adoption is self-selected.
SELECT nights>0 AS night_buyer,AVG(pre_orders)/8 AS prior_weekly_orders,
 AVG(days)/8 AS subsequent_weekly_day_orders FROM user_outcomes GROUP BY nights>0;
DROP TEMPORARY TABLE user_outcomes;
