-- Why did CPA move? CPA = eCPM / (1000 x CTR), so the log change splits exactly into
-- a price part (paying more per impression) and a response part (fewer clicks per impression).
WITH daily AS (
  SELECT i.log_date,
         1000.0 * SUM(i.paying_price / 100000.0) / COUNT(*) AS ecpm,
         1.0 * COUNT(c.bid_id) / COUNT(*)                   AS ctr
  FROM impressions i
  LEFT JOIN (SELECT DISTINCT bid_id FROM clicks) c USING (bid_id)
  WHERE i.advertiser_id = 2997
  GROUP BY i.log_date
),
first_day AS (
  SELECT *, FIRST_VALUE(ecpm) OVER (ORDER BY log_date) AS ecpm0,
            FIRST_VALUE(ctr)  OVER (ORDER BY log_date) AS ctr0
  FROM daily
)
SELECT log_date,
       ROUND(ecpm / (1000 * ctr), 3)                          AS cpa_cny,
       ROUND((ecpm / (1000 * ctr)) / (ecpm0 / (1000 * ctr0)), 2) AS cpa_index,
       ROUND(ecpm / ecpm0, 2)                                 AS price_index,
       ROUND(ctr0 / ctr, 2)                                   AS response_index,
       ROUND(100 * LN(ecpm / ecpm0) / NULLIF(LN((ecpm / ctr) / (ecpm0 / ctr0)), 0), 0) AS pct_of_change_from_price
FROM first_day
ORDER BY log_date;
