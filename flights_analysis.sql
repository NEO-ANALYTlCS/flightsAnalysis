-- CLEANING DATA

-- 1. Total rows
SELECT COUNT(*) AS TotalRows
FROM flights;

-- 2. Column NULL summary
SELECT
    COUNT(*) AS TotalRows,
    SUM(CASE WHEN TAIL_NUMBER IS NULL THEN 1 ELSE 0 END) AS TailNumber_NULLs,
    SUM(CASE WHEN DEPARTURE_TIME IS NULL THEN 1 ELSE 0 END) AS DepartureTime_NULLs,
    SUM(CASE WHEN ARRIVAL_TIME IS NULL THEN 1 ELSE 0 END) AS ArrivalTime_NULLs,
    SUM(CASE WHEN ARRIVAL_DELAY IS NULL THEN 1 ELSE 0 END) AS ArrivalDelay_NULLs,
    SUM(CASE WHEN CANCELLATION_REASON IS NULL THEN 1 ELSE 0 END) AS CancellationReason_NULLs
FROM flights;

-- 3. Distribution of DAY_OF_WEEK
SELECT DAY_OF_WEEK, COUNT(*) AS FlightCount
FROM flights
GROUP BY DAY_OF_WEEK
ORDER BY DAY_OF_WEEK;

-- 4. Distribution of CANCELLED flag
SELECT CANCELLED, COUNT(*) AS FlightCount
FROM flights
GROUP BY CANCELLED;


-- 5. Finding numerical values in string comlumns
SELECT 'AIRLINE' AS ColumnName, AIRLINE AS Value
FROM flights
WHERE TRY_CAST(AIRLINE AS INT) IS NOT NULL

UNION ALL

SELECT 'TAIL_NUMBER', TAIL_NUMBER
FROM flights
WHERE TRY_CAST(TAIL_NUMBER AS INT) IS NOT NULL

UNION ALL

SELECT 'ORIGIN_AIRPORT', ORIGIN_AIRPORT
FROM flights
WHERE TRY_CAST(ORIGIN_AIRPORT AS INT) IS NOT NULL

UNION ALL

SELECT 'DESTINATION_AIRPORT', DESTINATION_AIRPORT
FROM flights
WHERE TRY_CAST(DESTINATION_AIRPORT AS INT) IS NOT NULL

UNION ALL

SELECT 'CANCELLATION_REASON', CANCELLATION_REASON
FROM flights
WHERE TRY_CAST(CANCELLATION_REASON AS INT) IS NOT NULL;

	-- Numeric ORIGIN_AIRPORT codes
SELECT ORIGIN_AIRPORT
FROM flights f
LEFT JOIN airports a 
    ON f.ORIGIN_AIRPORT = a.IATA_CODE
WHERE TRY_CAST(f.ORIGIN_AIRPORT AS INT) IS NOT NULL
  AND a.IATA_CODE IS NULL
ORDER BY CAST(ORIGIN_AIRPORT AS INT);

	-- Numeric DESTINATION_AIRPORT codes
SELECT DESTINATION_AIRPORT
FROM flights f
LEFT JOIN airports a 
    ON f.DESTINATION_AIRPORT = a.IATA_CODE
WHERE TRY_CAST(f.DESTINATION_AIRPORT AS INT) IS NOT NULL
  AND a.IATA_CODE IS NULL
ORDER BY CAST(DESTINATION_AIRPORT AS INT);

	-- Replace numeric airport codes with 'UNKNOWN'
UPDATE flights
SET ORIGIN_AIRPORT = 'UNKNOWN'
WHERE TRY_CAST(ORIGIN_AIRPORT AS INT) IS NOT NULL;

UPDATE flights
SET DESTINATION_AIRPORT = 'UNKNOWN'
WHERE TRY_CAST(DESTINATION_AIRPORT AS INT) IS NOT NULL;

-- 6. Flag departure and arrival delays > 24 hours or 1440 mins
SELECT 
    FLIGHT_NUMBER,
    AIRLINE,
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    DEPARTURE_DELAY,
    ARRIVAL_DELAY
FROM flights
WHERE ABS(DEPARTURE_DELAY) > 1440 
   OR ABS(ARRIVAL_DELAY) > 1440
ORDER BY 
    CASE 
        WHEN ABS(DEPARTURE_DELAY) > 1440 THEN ABS(DEPARTURE_DELAY) 
        ELSE ABS(ARRIVAL_DELAY) 
    END DESC;

-- 7. Invalid or impossible times
SELECT *
FROM flights
WHERE TAXI_OUT < 0 
   OR TAXI_IN < 0
   OR AIR_TIME < 0;

-- 8. Zero distance flights
SELECT *
FROM flights
WHERE DISTANCE = 0 
  AND CANCELLED = 0 
  AND DIVERTED = 0;

-- 9. Missing key identifiers
SELECT *
FROM flights
WHERE TAIL_NUMBER IS NULL
  AND CANCELLED = 0;

-- 10. Impossible departure or arrival delays
SELECT *
FROM flights
WHERE SCHEDULED_DEPARTURE NOT BETWEEN 0 AND 2359
   OR SCHEDULED_ARRIVAL NOT BETWEEN 0 AND 2359;

-- 11. Mismatched delays
SELECT 
    FLIGHT_NUMBER,
    AIRLINE,
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    DEPARTURE_DELAY,
    ARRIVAL_DELAY,
    ABS(ARRIVAL_DELAY - DEPARTURE_DELAY) AS delay_difference
FROM flights
WHERE ABS(ARRIVAL_DELAY - DEPARTURE_DELAY) > 300  
  AND CANCELLED = 0
  AND DIVERTED = 0
ORDER BY delay_difference DESC;

-- Creating cleaned table excluding anomalies
SELECT *
INTO flights_cleaned
FROM flights
WHERE NOT (
    -- Exclude mismatched delays
    ABS(ARRIVAL_DELAY - DEPARTURE_DELAY) > 300
    
    -- Exclude impossible times
    OR (DEPARTURE_TIME < 0 OR DEPARTURE_TIME > 2359)
    OR (ARRIVAL_TIME < 0 OR ARRIVAL_TIME > 2359)
    
    -- Exclude extreme delays (> 24 hours)
    OR ABS(ARRIVAL_DELAY) > 1440
    OR ABS(DEPARTURE_DELAY) > 1440
);

ALTER TABLE flights
ADD FLIGHT_DATE DATE,
	CANCELLATION_REASON_DESC VARCHAR(50);

ALTER TABLE flights_cleaned
ADD FLIGHT_DATE DATE,
	CANCELLATION_REASON_DESC VARCHAR(50);

UPDATE flights
SET FLIGHT_DATE = TRY_CONVERT(DATE, CONCAT(YEAR, '-', MONTH, '-', DAY));

UPDATE flights
SET CANCELLATION_REASON_DESC = 
    CASE CANCELLATION_REASON
        WHEN 'A' THEN 'Carrier / Airline'
        WHEN 'B' THEN 'Weather'
        WHEN 'C' THEN 'NAS (Airspace System)'
        WHEN 'D' THEN 'Security'
        ELSE 'Not Applicable'
    END;

UPDATE flights_cleaned
SET FLIGHT_DATE = TRY_CONVERT(DATE, CONCAT(YEAR, '-', MONTH, '-', DAY));

UPDATE flights_cleaned
SET CANCELLATION_REASON_DESC = 
    CASE CANCELLATION_REASON
        WHEN 'A' THEN 'Carrier / Airline'
        WHEN 'B' THEN 'Weather'
        WHEN 'C' THEN 'NAS (Airspace System)'
        WHEN 'D' THEN 'Security'
        ELSE 'Not Applicable'
    END;

-- TIME & VOLUME TRENDS AND PERFORMANCE ANALYSIS OF FLIGHTS

-- 1. Flights per year-month
SELECT 
    YEAR,
    MONTH,
    COUNT(*) AS total_flights
FROM flights_cleaned
GROUP BY YEAR, MONTH
ORDER BY YEAR, MONTH;

-- 2. Flights per DAY_OF_WEEK
SELECT 
    DAY_OF_WEEK,
    COUNT(*) AS total_flights
FROM flights_cleaned
GROUP BY DAY_OF_WEEK
ORDER BY DAY_OF_WEEK;

-- 3. Monthly growth trend
SELECT 
    MONTH,
    COUNT(*) AS total_flights,
    ROUND(
        (COUNT(*) * 100.0 / 
            LAG(COUNT(*)) OVER (ORDER BY MONTH) - 100
        ), 2
    ) AS monthly_growth_percent
FROM flights_cleaned
GROUP BY MONTH
ORDER BY MONTH;

-- 4. Monthly seasonality pattern
SELECT 
    MONTH,
    COUNT(*) AS total_flights
FROM flights_cleaned
GROUP BY MONTH
ORDER BY MONTH;

-- 5. Average arrival delay by year-month
SELECT 
    YEAR,
    MONTH,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay
FROM flights_cleaned
WHERE ARRIVAL_DELAY IS NOT NULL
GROUP BY YEAR, MONTH
ORDER BY YEAR, MONTH;

-- 6. Average departure delay by year-month
SELECT 
    YEAR,
    MONTH,
    ROUND(AVG(DEPARTURE_DELAY), 2) AS avg_departure_delay
FROM flights_cleaned
WHERE DEPARTURE_DELAY IS NOT NULL
GROUP BY YEAR, MONTH
ORDER BY YEAR, MONTH;

-- 7. Delay trend by DAY_OF_WEEK
SELECT 
    DAY_OF_WEEK,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay,
    ROUND(AVG(DEPARTURE_DELAY), 2) AS avg_departure_delay
FROM flights_cleaned
WHERE ARRIVAL_DELAY IS NOT NULL OR DEPARTURE_DELAY IS NOT NULL
GROUP BY DAY_OF_WEEK
ORDER BY DAY_OF_WEEK;

-- 8. Peak delay months
SELECT 
    MONTH,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay,
    ROUND(AVG(DEPARTURE_DELAY), 2) AS avg_departure_delay
FROM flights_cleaned
WHERE ARRIVAL_DELAY IS NOT NULL OR DEPARTURE_DELAY IS NOT NULL
GROUP BY MONTH
ORDER BY avg_arrival_delay DESC;

-- 9. Delay distribution by year
SELECT 
    YEAR,
    COUNT(CASE WHEN ARRIVAL_DELAY <= 0 THEN 1 END) * 100.0 / COUNT(*) AS per_on_time,
    COUNT(CASE WHEN ARRIVAL_DELAY BETWEEN 1 AND 15 THEN 1 END) * 100.0 / COUNT(*) AS per_slight_delay,
    COUNT(CASE WHEN ARRIVAL_DELAY > 15 THEN 1 END) * 100.0 / COUNT(*) AS per_heavy_delay
FROM flights_cleaned
GROUP BY YEAR
ORDER BY YEAR;


-- AIRLINE AND AIRPORT PERFORMANCE

-- 1. Airline ranking by on-time performance
SELECT 
    AIRLINE,
    COUNT(*) AS total_flights,
    ROUND(AVG(CASE WHEN ARRIVAL_DELAY <= 0 THEN 1.0 ELSE 0 END) * 100, 2) AS per_on_time,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay
FROM flights_cleaned
GROUP BY AIRLINE
ORDER BY per_on_time DESC;

-- 2. Airline cancellation rate 
SELECT 
    AIRLINE,
    ROUND(SUM(CAST(CANCELLED AS INT)) * 100.0 / COUNT(*), 2) AS cancellation_rate_per
FROM flights
GROUP BY AIRLINE
ORDER BY cancellation_rate_per DESC;

-- 3. Busiest airport origin
SELECT 
    ORIGIN_AIRPORT,
    COUNT(*) AS flight_count
FROM flights_cleaned
GROUP BY ORIGIN_AIRPORT
ORDER BY flight_count DESC
OFFSET 0 ROWS FETCH NEXT 10 ROWS ONLY;

-- 4. Origin airports with highest departure delays
SELECT 
    ORIGIN_AIRPORT,
    ROUND(AVG(DEPARTURE_DELAY), 2) AS avg_dep_delay
FROM flights_cleaned
GROUP BY ORIGIN_AIRPORT
ORDER BY avg_dep_delay DESC
OFFSET 0 ROWS FETCH NEXT 10 ROWS ONLY;

-- 5. Origin airports with highest arrival delays
SELECT 
    DESTINATION_AIRPORT,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arr_delay
FROM flights_cleaned
GROUP BY DESTINATION_AIRPORT
ORDER BY avg_arr_delay DESC
OFFSET 0 ROWS FETCH NEXT 10 ROWS ONLY;

-- 6. Delay performance by route (origin to destination)
SELECT 
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    COUNT(*) AS total_flights,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay
FROM flights_cleaned
GROUP BY ORIGIN_AIRPORT, DESTINATION_AIRPORT
HAVING COUNT(*) > 500
ORDER BY avg_arrival_delay DESC
OFFSET 0 ROWS FETCH NEXT 10 ROWS ONLY;


-- AIRCRAFT AND OPERATIONAL ANALYSIS

-- 1. Aircraft utilization by tail number
SELECT 
    TAIL_NUMBER,
    COUNT(*) AS total_flights,
    ROUND(AVG(DEPARTURE_DELAY), 2) AS avg_dep_delay,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arr_delay
FROM flights_cleaned
WHERE TAIL_NUMBER IS NOT NULL
GROUP BY TAIL_NUMBER
ORDER BY total_flights DESC;

-- 2. Aircraft with high delays
SELECT 
    TAIL_NUMBER,
    COUNT(*) AS total_flights,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay
FROM flights_cleaned
WHERE TAIL_NUMBER IS NOT NULL
GROUP BY TAIL_NUMBER
HAVING COUNT(*) > 50 AND AVG(ARRIVAL_DELAY) > 30
ORDER BY avg_arrival_delay DESC;

-- 3. Distance v/s delay patterns
SELECT 
    ROUND(DISTANCE/100, 0)*100 AS distance_band,
    COUNT(*) AS total_flights,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay,
    ROUND(AVG(DEPARTURE_DELAY), 2) AS avg_departure_delay
FROM flights_cleaned
GROUP BY ROUND(DISTANCE/100, 0)*100
ORDER BY distance_band;

-- 4. Top 10 longest routes
SELECT 
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    MAX(DISTANCE) AS route_distance
FROM flights_cleaned
GROUP BY ORIGIN_AIRPORT, DESTINATION_AIRPORT
ORDER BY route_distance DESC
OFFSET 0 ROWS FETCH NEXT 10 ROWS ONLY;

-- 5. Short routes with high delays
SELECT 
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    ROUND(AVG(DISTANCE), 2) AS avg_distance,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arrival_delay
FROM flights_cleaned
GROUP BY ORIGIN_AIRPORT, DESTINATION_AIRPORT
HAVING AVG(DISTANCE) < 300 AND AVG(ARRIVAL_DELAY) > 20
ORDER BY avg_arrival_delay DESC;

-- 6. Low utilization aircraft
SELECT 
    TAIL_NUMBER,
    COUNT(*) AS total_flights
FROM flights_cleaned
WHERE TAIL_NUMBER IS NOT NULL
GROUP BY TAIL_NUMBER
HAVING COUNT(*) < 5
ORDER BY total_flights ASC;


-- DELAY BREAKDOWN AND CATEGORIZATION

-- 1. Delay contributors by type and airline
SELECT 
    ROUND(SUM(AIR_SYSTEM_DELAY) / SUM(CASE WHEN AIR_SYSTEM_DELAY IS NOT NULL THEN 1 ELSE 0 END), 2) AS avg_air_system_delay,
    ROUND(SUM(SECURITY_DELAY) / SUM(CASE WHEN SECURITY_DELAY IS NOT NULL THEN 1 ELSE 0 END), 2) AS avg_security_delay,
    ROUND(SUM(AIRLINE_DELAY) / SUM(CASE WHEN  AIRLINE_DELAY IS NOT NULL THEN 1 ELSE 0 END), 2) AS avg_airline_delay,
    ROUND(SUM(LATE_AIRCRAFT_DELAY) / SUM(CASE WHEN LATE_AIRCRAFT_DELAY IS NOT NULL THEN 1 ELSE 0 END), 2) AS avg_late_aircraft_delay,
    ROUND(SUM(WEATHER_DELAY) / SUM(CASE WHEN WEATHER_DELAY IS NOT NULL THEN 1 ELSE 0 END), 2) AS avg_weather_delay
FROM flights_cleaned
GROUP BY AIRLINE
ORDER BY AIRLINE;

-- 2. Cancellations by reasons and airline
SELECT 
    CANCELLATION_REASON_DESC,
    COUNT(*) AS cancellations
FROM flights
WHERE CANCELLED = 1
GROUP BY AIRLINE, CANCELLATION_REASON_DESC
ORDER BY AIRLINE, cancellations DESC;

-- 3. On-time performance bucket
SELECT 
    CASE 
        WHEN ARRIVAL_DELAY <= 0 THEN 'On Time'
        WHEN ARRIVAL_DELAY BETWEEN 1 AND 15 THEN 'Minor Delay'
        WHEN ARRIVAL_DELAY BETWEEN 16 AND 30 THEN 'Significant Delay'
        WHEN ARRIVAL_DELAY BETWEEN 31 AND 60 THEN 'Severe Delay'
        ELSE 'Extreme Delay'
    END AS arr_delay_bucket,
    COUNT(*) AS total_flights
FROM flights_cleaned
GROUP BY DESTINATION_AIRPORT, 
    CASE 
        WHEN ARRIVAL_DELAY <= 0 THEN 'On Time'
        WHEN ARRIVAL_DELAY BETWEEN 1 AND 15 THEN 'Minor Delay'
        WHEN ARRIVAL_DELAY BETWEEN 16 AND 30 THEN 'Significant Delay'
        WHEN ARRIVAL_DELAY BETWEEN 31 AND 60 THEN 'Severe Delay'
        ELSE 'Extreme Delay'
    END
ORDER BY DESTINATION_AIRPORT, total_flights DESC;
	-- For departure delays
SELECT 
    CASE 
        WHEN DEPARTURE_DELAY <= 0 THEN 'On Time'
        WHEN DEPARTURE_DELAY BETWEEN 1 AND 15 THEN 'Minor Delay'
        WHEN DEPARTURE_DELAY BETWEEN 16 AND 30 THEN 'Significant Delay'
        WHEN DEPARTURE_DELAY BETWEEN 31 AND 60 THEN 'Severe Delay'
        ELSE 'Extreme Delay'
    END AS dep_delay_bucket,
    COUNT(*) AS total_flights
FROM flights_cleaned
GROUP BY ORIGIN_AIRPORT,
    CASE 
        WHEN DEPARTURE_DELAY <= 0 THEN 'On Time'
        WHEN DEPARTURE_DELAY BETWEEN 1 AND 15 THEN 'Minor Delay'
        WHEN DEPARTURE_DELAY BETWEEN 16 AND 30 THEN 'Significant Delay'
        WHEN DEPARTURE_DELAY BETWEEN 31 AND 60 THEN 'Severe Delay'
        ELSE 'Extreme Delay'
    END
ORDER BY ORIGIN_AIRPORT, total_flights DESC;

-- 4. Departure delay impact on arrival delay
WITH airport_delays AS (
    SELECT 
        a.AIRPORT,
        COUNT(*) AS n,
        SUM(f.DEPARTURE_DELAY) AS sum_x,
        SUM(f.ARRIVAL_DELAY) AS sum_y,
        SUM(f.DEPARTURE_DELAY * f.ARRIVAL_DELAY) AS sum_xy,
        SUM(f.DEPARTURE_DELAY * f.DEPARTURE_DELAY) AS sum_x2,
        SUM(f.ARRIVAL_DELAY * f.ARRIVAL_DELAY) AS sum_y2,
        AVG(f.DEPARTURE_DELAY) AS avg_departure_delay,
        AVG(f.ARRIVAL_DELAY) AS avg_arrival_delay
    FROM flights_cleaned f
    JOIN airports a 
        ON f.ORIGIN_AIRPORT = a.IATA_CODE
    WHERE f.DEPARTURE_DELAY IS NOT NULL
      AND f.ARRIVAL_DELAY IS NOT NULL
    GROUP BY a.AIRPORT, f.ORIGIN_AIRPORT
)
SELECT 
    AIRPORT,
    ROUND(avg_departure_delay, 2) AS avg_departure_delay,
    ROUND(avg_arrival_delay, 2) AS avg_arrival_delay,
    ROUND(
        (n * sum_xy - sum_x * sum_y) /
        (SQRT(n * sum_x2 - sum_x * sum_x) * SQRT(n * sum_y2 - sum_y * sum_y)), 4
    ) AS correlation_dep_arr
FROM airport_delays
ORDER BY correlation_dep_arr DESC;

-- 5. Delay heatmap: AIRLINE X DAY_OF_WEEK
SELECT 
    AIRLINE,
    MONTH,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS avg_arr_delay
FROM flights_cleaned
GROUP BY AIRLINE, MONTH
ORDER BY AIRLINE, MONTH;