# Why a mobile campaign's CPA tripled in three days

A SQL diagnostic on public real-time-bidding logs. I wrote it to show how I'd look for CPA drift by geo and format in a DSP's data.

**Short answer:** cost per action went from ¥0.062 to ¥0.205 in three days. About 90% of that came from people clicking less, not from paying more per impression. It happened in nearly every region at once, so cutting geos alone won't fix it. The one structural leak is below-the-fold placements. They cost more per impression than above-the-fold, returned about half as much per yuan, and their share of spend doubled.

## Data

[iPinYou](https://www.kaggle.com/datasets/lastsummer/ipinyou) published DSP logs for its 2013 RTB competition. They contain every won impression with region, placement, ad slot and clearing price, plus click and conversion logs keyed by the same bid id. I used season 3 (19–27 Oct 2013) and focused on **advertiser 2997**, the only all-mobile campaign:

- 311,446 impressions on 320×50 mobile slots, 23–26 Oct
- 1,382 clicked impressions, ¥196 spend
- 230k distinct users across 33 regions

That campaign logs clicks but no conversions, so **action = click** and **CPA = cost per click** here. For an install campaign, you'd swap the clicks join for the install postback and leave the rest of the SQL as it is. Prices are second-price clearing prices in RMB fen per 1,000 impressions, converted to yuan in the queries.

## What I found

**1. CPA roughly tripled after launch day.** ([01_daily_cpa.sql](sql/01_daily_cpa.sql))

| Date | Impressions | Spend (¥) | Clicks | eCPM (¥) | CTR | CPA (¥) | Below-fold share of spend |
|---|---:|---:|---:|---:|---:|---:|---:|
| 23 Oct | 55,360 | 31.72 | 515 | 0.573 | 0.93% | 0.062 | 7.6% |
| 24 Oct | 90,277 | 55.27 | 327 | 0.612 | 0.36% | 0.169 | 7.6% |
| 25 Oct | 109,232 | 73.63 | 360 | 0.674 | 0.33% | 0.205 | 15.3% |
| 26 Oct | 56,577 | 35.68 | 180 | 0.631 | 0.32% | 0.198 | 16.1% |

The campaign started at 4 pm on 23 Oct, so day one is only an evening. To check that the jump wasn't just an hour-of-day effect, I compared the same 16:00–19:59 window each day. CPA still went from ¥0.062 to ¥0.161–0.209.

**2. It's a response problem, not a price problem.** ([03_price_vs_response.sql](sql/03_price_vs_response.sql))
CPA = eCPM ÷ (1,000 × CTR), so the change splits exactly into a price factor and a response factor. By 25 Oct, CPA was 3.32× day one. Price explains 1.18× of that and the CTR drop explains 2.82×. Only 7–14% of the change on a log scale came from price. Raising or lowering bids would not have brought CPA back.

**3. The drift hit almost every region at once.** ([02_cpa_drift_by_geo_placement.sql](sql/02_cpa_drift_by_geo_placement.sql))
Each region × placement cell is compared with its own cumulative CPA on earlier days. A cell is flagged at 1.5× or more, with at least 20 baseline clicks and 5 that day. On 24 Oct, 7 above-the-fold region cells were flagged, covering 52% of that day's spend. Guangdong was 2.7× baseline and Zhejiang 4.3×. A problem this broad points at the creative, the audience or the supply, not at geo targeting.

**4. Below-the-fold placements are a leak.**
After launch day, below-the-fold impressions cleared at a similar or higher eCPM than above-the-fold. Their CPA was **¥0.343 against ¥0.177**, 1.9× worse, yet their share of spend doubled from 7.6% to about 16%.

**5. It isn't frequency.** 81% of spend went to a user's first impression, and the campaign averaged 1.2–1.4 impressions per user per day. Fatigue from over-serving the same people can't explain a 3× move.

**6. The traffic mix changed.** 86–95% of impressions have no domain (likely in-app). Impressions on named mobile-web domains rose from 4.5% to 15% of the daily mix, mostly at 0.1–0.4% CTR. But CTR on no-domain traffic also fell, from 1.0% to 0.37%. So the launch evening looks like the outlier, and the settled rate is closer to the truth.

## What I'd cut or scale

Judged on 24–26 Oct, with launch evening excluded and only cells with 15 or more clicks called. The campaign CPA over those days was ¥0.190. ([04_cut_or_scale.sql](sql/04_cut_or_scale.sql))

- **Scale (CPA at or below 0.8× campaign):** Anhui, Jiangxi, Hunan, Liaoning, Shanxi, all above the fold. Hunan is the only one with real volume (71 clicks at ¥0.120).
- **Bid down:** Beijing (¥0.238, 1.26×) and Shanghai (¥0.293, 1.55×). This is the usual tier-1 pattern of pricier, less responsive users.
- **Cap below-the-fold** across all regions, or bid it down by about half to match its CPA ratio.
- **Hold:** Guangdong, Jiangsu, Hebei and Tianjin sit within ±3% of campaign CPA and carry 29% of spend.
- **Change how drift is measured:** use matched hours and exclude a campaign's first day from the baseline. Otherwise every launch looks like it's falling apart.

## What I couldn't check

- Installs or anything after the click. This campaign has no conversion log, so the scale and cut lists optimise CPC, not CPI.
- What the creatives looked like. The creative id changed on 25 Oct (11908 → 12782 and 12987), but CTR had already dropped on 24 Oct with the original creative.
- App names. In-app supply has no domain or bundle id in this data, so a supply-path cut by app isn't possible here.
- Statistical significance per cell. Thresholds are volume floors, not tests. With 5–75 clicks per cell, I'd treat the calls as hypotheses for a bid test.

## Run it

```bash
# download training3rd/imp.*, clk.*, conv.* and region.en.txt from the Kaggle dataset above into ./s3
python3 scripts/load_ipinyou.py s3 ipinyou_s3.db
sqlite3 -column -header ipinyou_s3.db < sql/01_daily_cpa.sql
```

The queries are SQLite 3.25 or later (CTEs and window functions) and port to Postgres or BigQuery with only date-function changes. Query outputs are in [results/](results/).

Jai Wadhwa · [LinkedIn](https://www.linkedin.com/in/jai-wadhwa-8a0b631ba) · jai.w8a@gmail.com
