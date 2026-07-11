-- OBJECTIVE 4: PATIENT DEMOGRAPHICS & PROCEDURE PATTERNS
-- a. How does procedure frequency vary across patient age groups (e.g., 0-17, 18-34, 35-54, 55-74, 75+)?
-- b. Are there differences in the types of procedures performed between male and female patients?
-- c. Do certain procedures cluster around specific age bands, and if so, which ones stand out the most?


-- The idea here is simple: not all age groups use healthcare the same way.
-- Elderly patients tend to have more procedures, but we want the data to confirm
-- (or challenge) that assumption. We bucket ages into clinical bands that are
-- standard in most health analytics frameworks.
SELECT CASE
        WHEN EXTRACT(
            YEAR
            FROM AGE(p.birthdate)
        ) BETWEEN 0 AND 17 THEN '0-17 (Paediatric)'
        WHEN EXTRACT(
            YEAR
            FROM AGE(p.birthdate)
        ) BETWEEN 18 AND 34 THEN '18-34 (Young Adult)'
        WHEN EXTRACT(
            YEAR
            FROM AGE(p.birthdate)
        ) BETWEEN 35 AND 54 THEN '35-54 (Middle-Aged)'
        WHEN EXTRACT(
            YEAR
            FROM AGE(p.birthdate)
        ) BETWEEN 55 AND 74 THEN '55-74 (Older Adult)'
        ELSE '75+ (Aged)'
    END AS age_group,
    COUNT(pr.encounter) AS total_procedures,
    COUNT(DISTINCT pr.patient) AS unique_patients,
    -- procedures per patient gives a more insightful picture than raw volume alone.
    -- a group with 5 patients and 50 procedures tells a different story
    -- than a group with 500 patients and 50 procedures.
    ROUND(
        COUNT(pr.encounter)::NUMERIC / NULLIF(COUNT(DISTINCT pr.patient), 0),
        2
    ) AS avg_procedures_per_patient
FROM procedures pr
    JOIN patients p ON pr.patient = p.id
GROUP BY age_group
ORDER BY total_procedures DESC;


-- Raw counts alone will be misleading if one gender significantly outnumbers
-- the other in the dataset. So we bring in pct_of_gender_total — this tells
-- us how important a given procedure is *within* each gender's own activity,
-- making the comparison fair regardless of population size differences.
WITH gender_procedure_counts AS (
    SELECT p.gender,
        pr.description AS procedure_name,
        COUNT(*) AS procedure_count
    FROM procedures pr
        JOIN patients p ON pr.patient = p.id
    WHERE p.gender IN ('M', 'F') -- exclude unknowns / nulls from skewing results
    GROUP BY p.gender,
        pr.description
    ),
    gender_totals AS (
        -- we need each gender's grand total to compute the percentage below
        SELECT gender,
            SUM(procedure_count) AS total_for_gender
        FROM gender_procedure_counts
        GROUP BY gender
    )
SELECT gpc.gender,
    gpc.procedure_name,
    gpc.procedure_count,
    ROUND(
        100.0 * gpc.procedure_count / gt.total_for_gender,
        2
    ) AS pct_of_gender_total -- percentage of the gender total
FROM gender_procedure_counts gpc
    JOIN gender_totals gt ON gpc.gender = gt.gender
ORDER BY gpc.gender,
    gpc.procedure_count DESC;
 

-- This is the most interesting of the three questions because it gets at
-- clinical patterns — are hip replacements really a 75+ thing? Is appendectomy
-- peaking in young adults? We use RANK() here rather than just ORDER BY
-- so we can surface the #1 procedure per age group cleanly, even if we later
-- want to extend this to top 3 or top 5 per group without rewriting the logic.
WITH age_procedure_counts AS (
    SELECT CASE
            WHEN EXTRACT(
                YEAR
                FROM AGE(p.birthdate)
            ) BETWEEN 0 AND 17 THEN '0-17 (Paediatric)'
            WHEN EXTRACT(
                YEAR
                FROM AGE(p.birthdate)
            ) BETWEEN 18 AND 34 THEN '18-34 (Young Adult)'
            WHEN EXTRACT(
                YEAR
                FROM AGE(p.birthdate)
            ) BETWEEN 35 AND 54 THEN '35-54 (Middle-Aged)'
            WHEN EXTRACT(
                YEAR
                FROM AGE(p.birthdate)
            ) BETWEEN 55 AND 74 THEN '55-74 (Older Adult)'
            ELSE '75+ (Senior)'
        END AS age_group,
        pr.description AS procedure_name,
        COUNT(*) AS procedure_count
    FROM procedures pr
        JOIN patients p ON pr.patient = p.id
    GROUP BY age_group,
        pr.description
),
ranked AS (
    SELECT age_group,
        procedure_name,
        procedure_count,
        -- RANK() handles ties gracefully — if two procedures are equally common
        -- in an age group, both get rank 1 instead of one being arbitrarily dropped.
        RANK() OVER (
            PARTITION BY age_group
            ORDER BY procedure_count DESC
        ) AS rank_within_group
    FROM age_procedure_counts
)
SELECT age_group,
    procedure_name,
    procedure_count,
    rank_within_group
FROM ranked
WHERE rank_within_group <= 3 -- top 3 per age band; change to 1 for just the dominant procedure
ORDER BY age_group,
    rank_within_group;