-- Daily cost per action for the mobile campaign (advertiser 2997), overall and by placement.
-- The campaign only logs clicks, so the action is a click (CPA = cost per click).
-- paying_price is the second-price clearing price in RMB fen per 1,000 impressions.
WITH imp AS (
  SELECT i.log_date,
         i.slot_visibility                       AS placement,
         i.paying_price / 1000.0 / 100.0         AS cost_cny,
         (c.bid_id IS NOT NULL)                  AS clicked
  FROM impressions i
  LEFT JOIN (SELECT DISTINCT bid_id FROM clicks) c USING (bid_id)
  WHERE i.advertiser_id = 2997
)
SELECT log_date,
       COUNT(*)                                          AS impressions,
       ROUND(SUM(cost_cny), 2)                           AS spend_cny,
       SUM(clicked)                                      AS actions,
       ROUND(1000.0 * SUM(cost_cny) / COUNT(*), 3)       AS ecpm_cny,
       ROUND(100.0 * SUM(clicked) / COUNT(*), 3)         AS ctr_pct,
       ROUND(SUM(cost_cny) / NULLIF(SUM(clicked), 0), 3) AS cpa_cny,
       ROUND(100.0 * SUM(CASE WHEN placement = 'OtherView' THEN cost_cny END) / SUM(cost_cny), 1) AS below_fold_spend_pct
FROM imp
GROUP BY log_date
ORDER BY log_date;
