-- Which region x placement cells to cut or scale, judged on the settled period (after launch day).
-- Each cell's CPA is compared with the campaign's CPA over the same days; cells need 15+ actions to be judged.
WITH settled AS (
  SELECT r.region, i.slot_visibility AS placement,
         i.paying_price / 100000.0 AS cost_cny,
         (c.bid_id IS NOT NULL)    AS clicked
  FROM impressions i
  JOIN regions r USING (region_id)
  LEFT JOIN (SELECT DISTINCT bid_id FROM clicks) c USING (bid_id)
  WHERE i.advertiser_id = 2997
    AND i.log_date > '2013-10-23'          -- launch evening excluded
    AND i.slot_visibility IN ('FirstView', 'OtherView')
),
cells AS (
  SELECT region, placement, COUNT(*) AS imps, SUM(cost_cny) AS spend, SUM(clicked) AS actions
  FROM settled GROUP BY 1, 2
),
scored AS (
  SELECT *,
         spend / NULLIF(actions, 0)                                     AS cpa,
         SUM(spend) OVER () / SUM(actions) OVER ()                      AS campaign_cpa,
         RANK() OVER (ORDER BY spend / NULLIF(actions, 0))               AS cpa_rank
  FROM cells
)
SELECT region, placement, imps, ROUND(spend, 2) AS spend_cny, actions,
       ROUND(cpa, 3) AS cpa_cny,
       ROUND(cpa / campaign_cpa, 2) AS cpa_vs_campaign,
       CASE WHEN actions < 15 THEN 'too small to call'
            WHEN cpa <= 0.8 * campaign_cpa THEN 'scale'
            WHEN cpa >= 1.25 * campaign_cpa THEN 'cut or bid down'
            ELSE 'hold' END AS call
FROM scored
WHERE spend >= 2
ORDER BY CASE WHEN actions < 15 THEN 3 WHEN cpa <= 0.8 * campaign_cpa THEN 0 WHEN cpa >= 1.25 * campaign_cpa THEN 1 ELSE 2 END, cpa;
