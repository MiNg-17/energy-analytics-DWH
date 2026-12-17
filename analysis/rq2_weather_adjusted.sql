-- RQ2: association between Zurich weather, Swiss solar generation and Swiss day-ahead prices,
-- 2024 and 2025. Same method as rq2_solar_price_association.sql.
--
-- Result of query 1 (run in Athena on 17.12.2026):
--   variable                  r_2024   r_2025   slope_raw  r_within  slope_within
--   solar generation (GW)     -0.465   -0.644    -16.7714    -0.142       -8.1406
--   temperature (deg C)       -0.498   -0.534     -2.6962    -0.203       -1.7396
--   radiation (W/m2)          -0.427   -0.591     -0.0942    -0.163       -0.0569
--   radiation, shifted 1 h    -0.444   -0.620     -0.0985    -0.167       -0.0584
-- "within" = after removing the average of each local hour and month.
-- Shifted: Open-Meteo reports radiation as the mean of the PRECEDING hour, so the value
-- of the next time_key belongs to the hour for which the price applies.

-- Run query 1 and query 2 one after the other (Athena runs one statement at a time).

-- Query 1
WITH base AS (
    SELECT m.year, m.local_hour, m.local_month, m.price_eur_mwh AS price,
           s.solar_mw / 1000.0                           AS solar_gw,
           CAST(m.temperature_2m AS double)              AS temperature,
           CAST(m.shortwave_radiation AS double)         AS radiation,
           LEAD(CAST(m.shortwave_radiation AS double)) OVER (ORDER BY m.time_key) AS radiation_shifted
    FROM energy_gold.mart_weather_holiday_prices m
    JOIN energy_gold.fact_solar_hourly s
      ON s.time_key = m.time_key AND s.country = 'CH'
),
variables AS (
    SELECT year, local_hour, local_month, price, 'solar generation (GW)' AS variable, solar_gw AS x FROM base WHERE solar_gw IS NOT NULL
    UNION ALL
    SELECT year, local_hour, local_month, price, 'temperature (deg C)' AS variable, temperature AS x FROM base WHERE temperature IS NOT NULL
    UNION ALL
    SELECT year, local_hour, local_month, price, 'radiation (W/m2)' AS variable, radiation AS x FROM base WHERE radiation IS NOT NULL
    UNION ALL
    SELECT year, local_hour, local_month, price, 'radiation, shifted 1 h' AS variable, radiation_shifted AS x FROM base WHERE radiation_shifted IS NOT NULL
),
demeaned AS (
    SELECT variable, year, price, x,
           price - AVG(price) OVER (PARTITION BY variable, local_hour, local_month) AS y_within,
           x     - AVG(x)     OVER (PARTITION BY variable, local_hour, local_month) AS x_within
    FROM variables
)
SELECT variable,
       ROUND(corr(price, x) FILTER (WHERE year = 2024), 3) AS r_2024,
       ROUND(corr(price, x) FILTER (WHERE year = 2025), 3) AS r_2025,
       ROUND(regr_slope(price, x), 4)                      AS slope_raw,
       ROUND(corr(y_within, x_within), 3)                  AS r_within,
       ROUND(regr_slope(y_within, x_within), 4)            AS slope_within,
       COUNT(*)                                            AS n_hours
FROM demeaned
GROUP BY variable
ORDER BY variable;

-- Query 2: negative prices. Result (17.12.2026): 595 of 17,544 hours, 97 % starting between 09:00 and 17:00.
SELECT COUNT(*)                                                           AS n_hours,
       COUNT_IF(price_eur_mwh < 0)                                        AS negative_hours,
       ROUND(100.0 * COUNT_IF(price_eur_mwh < 0 AND local_hour BETWEEN 9 AND 17)
             / COUNT_IF(price_eur_mwh < 0), 1)                            AS pct_daytime
FROM energy_gold.mart_weather_holiday_prices;
