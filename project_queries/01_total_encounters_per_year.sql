-- OBJECTIVE 1: ENCOUNTERS OVERVIEW
-- a. How many total encounters occurred each year?
-- b. For each year, what percentage of all encounters belonged to each encounter class
-- (ambulatory, outpatient, wellness, urgent care, emergency, and inpatient)?

SELECT EXTRACT(
        YEAR
        FROM encounter_start_time
    ) AS encounter_year,
    -- assuming each encounter lasted within the same year it started; if not, 
    -- I might need to consider the end time as well.
    count(*) AS total_encounters,
    encounter_class,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(
            PARTITION BY EXTRACT(
                YEAR
                FROM encounter_start_time
            )
        ),
        2
    ) AS percentage_of_total_encounters -- the objective is to calculate the percentage of encounters for each encounter class per year.
    -- hence, I chose to partition by the year of the encounter start time to get the total encounters for that year and then calculate the percentage for each encounter class within that year.
FROM encounters
GROUP BY encounter_year,
    encounter_class
ORDER BY encounter_year ASC,
    percentage_of_total_encounters ASC;
-- c. What percentage of encounters were over 24 hours versus under 24 hours?
SELECT CASE
        WHEN EXTRACT(
            EPOCH
            FROM (encounter_stop_time - encounter_start_time)
        ) / 3600 > 24 -- this calculates the duration of the encounter in hours by taking the difference between 
        -- the stop and start times, converting it to seconds (EPOCH), and then dividing by 3600 to get hours.
        -- If this value is greater than 24, it categorizes the encounter as 'Over 24 hours'.
        THEN 'Over 24 hours'
        ELSE 'Under 24 hours'
    END AS encounter_duration_category,
    COUNT(*) AS total_encounters,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(),
        2
    ) AS percentage_of_total_encounters
FROM encounters
GROUP BY encounter_duration_category;
    /*
     I wrote this query to confirm the results of my previous query that returns the total number of encounters 
     categorized by their duration (over or under 24 hours).
     -- SELECT COUNT(*) AS total_encounters
     -- FROM encounters;
     */