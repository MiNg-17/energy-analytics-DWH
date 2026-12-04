-- RQ2: association between Swiss national solar generation and Swiss day-ahead prices
-- for 2024 and 2025.
--
-- raw                 : slope and correlation of price on solar generation across all hours.
-- within hour x month : the same after removing the average of each local hour and month
--                       (equivalent to an OLS slope with hour-by-month fixed effects).
--                       Hours are compared only with hours at the same time of day in the
--                       same month, so the daily and seasonal pattern does not drive the result.
--
-- Unit of the slope: change in EUR/MWh per additional GW of solar generation.
-- Result (run on 04.12.2026, 17,544 hours):
--   raw                  -16.77 EUR/MWh per GW, r = -0.51
--   within hour x month   -8.14 EUR/MWh per GW, r = -0.14

WITH base AS (
    SELECT
        t.local_hour,
        t.local_month,
        CAST(p.price_eur_mwh AS double) AS price,
        s.solar_mw / 1000.0             AS solar_gw
    FROM energy_gold.dim_time t
    JOIN energy_gold.fact_price_hourly p
      ON p.time_key = t.time_key AND p.bidding_zone = 'CH'
    JOIN energy_gold.fact_solar_hourly s
      ON s.time_key = t.time_key AND s.country = 'CH'
    WHERE t.local_date BETWEEN DATE '2024-01-01' AND DATE '2025-12-31'
),
demeaned AS (
    SELECT
        price    - AVG(price)    OVER (PARTITION BY local_hour, local_month) AS y,
        solar_gw - AVG(solar_gw) OVER (PARTITION BY local_hour, local_month) AS x
    FROM base
)
SELECT 'raw' AS model,
       regr_slope(price, solar_gw) AS eur_mwh_per_gw,
       corr(price, solar_gw)       AS correlation,
       COUNT(*)                    AS n_hours
FROM base
UNION ALL
SELECT 'within hour x month',
       regr_slope(y, x),
       corr(y, x),
       COUNT(*)
FROM demeaned;
