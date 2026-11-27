-- Flag CPA drift by region and placement.
-- Baseline = the cell's own CPA on all earlier days (cumulative, so small cells are not judged on one day).
-- A cell is flagged when today's CPA is at least 1.5x its baseline, with enough volume to mean something.
WITH imp AS (
  SELECT i.log_date, r.region, i.slot_visibility AS placement,
         i.paying_price / 100000.0 AS cost_cny,
         (c.bid_id IS NOT NULL)    AS clicked
  FROM impressions i
  JOIN regions r USING (region_id)
  LEFT JOIN (SELECT DISTINCT bid_id FROM clicks) c USING (bid_id)
  WHERE i.advertiser_id = 2997
),
daily AS (
  SELECT log_date, region, placement,
         COUNT(*) AS imps, SUM(cost_cny) AS spend, SUM(clicked) AS actions
  FROM imp
  GROUP BY 1, 2, 3
),
with_baseline AS (
  SELECT d.*,
         spend / NULLIF(actions, 0) AS cpa,
         SUM(spend)   OVER w_prior  AS prior_spend,
         SUM(actions) OVER w_prior  AS prior_actions,
         spend / SUM(spend) OVER (PARTITION BY log_date) AS share_of_day_spend
  FROM daily d
  WINDOW w_prior AS (PARTITION BY region, placement ORDER BY log_date
                     ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING)
)
SELECT log_date, region, placement, imps,
       ROUND(spend, 2)                              AS spend_cny,
       actions,
       ROUND(cpa, 3)                                AS cpa_cny,
       ROUND(prior_spend / prior_actions, 3)        AS baseline_cpa_cny,
       ROUND(cpa / (prior_spend / prior_actions), 2) AS cpa_vs_baseline,
       ROUND(100 * share_of_day_spend, 1)           AS pct_of_day_spend
FROM with_baseline
WHERE prior_actions >= 20          -- baseline built on at least 20 actions
  AND actions >= 5                 -- today has enough actions to read
  AND cpa >= 1.5 * prior_spend / prior_actions
ORDER BY log_date, spend DESC;
