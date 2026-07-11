-- OBJECTIVE 3: PATIENT BEHAVIOR ANALYSIS
-- a. How many unique patients were admitted each quarter over time?
-- b. How many patients were readmitted within 30 days of a previous encounter?
-- c. Which patients had the most readmissions?
SELECT EXTRACT(
        YEAR
        FROM encounter_start_time
    ) AS a_year,
    EXTRACT(
        QUARTER
        FROM encounter_start_time
    ) AS yr_quarter,
    COUNT(DISTINCT patient) AS unique_patients_admitted
FROM encounters
GROUP BY a_year,
    yr_quarter
ORDER BY a_year ASC,
    yr_quarter ASC;


-- this query focuses on sub-query b.
SELECT
    a.patient,
    a.encounter_start_time AS first_admission,
    b.encounter_start_time AS readmission,
    b.encounter_start_time - a.encounter_start_time AS days_between
FROM encounters a
JOIN encounters b
    ON  a.patient = b.patient                          -- same patient
    AND b.encounter_start_time > a.encounter_start_time -- a second/third/fourth encounter must occur only after the first encounter
    AND b.encounter_start_time <= a.encounter_start_time + INTERVAL '30 days'


SELECT
-- Using this query we can know the number of times each patient ever visited or got admitted.
-- hence, we can deduce the ones with the most visits.
    patient,
    COUNT(*) AS number_of_ecounters
FROM encounters
GROUP BY patient
ORDER BY number_of_ecounters DESC
LIMIT 10   -- intentionally limiting to 10 in order to only see the top 10 patients with the most visits.

 