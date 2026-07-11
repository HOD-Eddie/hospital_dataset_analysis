 -- OBJECTIVE 5: PROCEDURE COST OUTLIER DETECTION
 -- a. For each procedure type, what is the average and standard deviation of base cost?
-- b. Which individual procedure instances deviate the most (e.g., more than 2 standard deviations) from the average cost for their procedure type?
-- c. Are cost outliers concentrated among specific payers, encounter classes, or patient age groups?


-- Cost outlier detection is a staple in healthcare analytics and revenue cycle
-- management. The goal isn't just to find expensive procedures — it's to find
-- procedures that are *unexpectedly* expensive relative to their own baseline.
-- A $50,000 surgery isn't an outlier if it always costs $50,000.
-- A $500 blood test is a serious outlier if it normally costs $20.
-- Standard deviation is the right tool for this because it's self-calibrating
-- per procedure type — apples stay with apples.
 
-- We start here because 5b and 5c both depend on these baselines.
-- Always establish your reference distribution before hunting for outliers —
-- you cannot define "abnormal" without first defining "normal."
-- STDDEV_POP vs STDDEV_SAMP: we use STDDEV_POP here because we're treating
-- the encounters table as the full population of recorded procedures,
-- not a sample drawn from a larger universe.
SELECT pr.description AS procedure_name,
    COUNT(*) AS total_instances,
    ROUND(AVG(pr.base_cost)::NUMERIC, 2) AS avg_base_cost,
    ROUND(STDDEV_POP(pr.base_cost)::NUMERIC, 2) AS stddev_base_cost,
    ROUND(MIN(pr.base_cost)::NUMERIC, 2) AS min_cost,
    ROUND(MAX(pr.base_cost)::NUMERIC, 2) AS max_cost,
    -- the coefficient of variation (CV) tells you how volatile a procedure's
    -- cost is relative to its own average. A CV of 0 means every instance
    -- costs exactly the same. A high CV is a red flag worth investigating.
    ROUND(
        100.0 * STDDEV_POP(pr.base_cost) / NULLIF(AVG(pr.base_cost), 0),
        2
    ) AS cost_variability_pct
FROM procedures pr
GROUP BY pr.description
HAVING COUNT(*) > 5 -- exclude procedure types with too few instances;
    -- stddev on 2-3 rows is statistically meaningless
    -- and will produce misleading outlier flags downstream
ORDER BY stddev_base_cost DESC;

-- 5b. Individual procedure instances deviating more than 2 standard deviations
 -- The 2-SD rule comes from the empirical rule (68-95-99.7):
-- in a normal distribution, ~95% of values fall within 2 SDs of the mean.
-- Anything outside that band is in the top/bottom ~2.5% — genuinely unusual.
-- We compute the stats once in a CTE and join back, which is cleaner and
-- more performant than repeating window functions across every column.
SELECT * FROM procedures;
WITH procedure_stats AS (
    -- step 1: establish the baseline per procedure type
    SELECT description,
        AVG(base_cost) AS avg_cost,
        STDDEV_POP(base_cost) AS stddev_cost
    FROM procedures
    GROUP BY description
    HAVING COUNT(*) > 5
),
flagged_procedures AS (
    -- step 2: score every individual instance against its procedure's baseline
    SELECT 
        pr.patient,
        pr.encounter,
        pr.description AS procedure_name,
        pr.base_cost,
        ROUND(ps.avg_cost::NUMERIC, 2) AS procedure_avg_cost,
        ROUND(ps.stddev_cost::NUMERIC, 2) AS procedure_stddev,
        -- the z-score tells you exactly HOW many standard deviations this
        -- instance sits from its procedure's mean. A z-score of 3.5 means
        -- this cost is 3.5 SDs above average — extremely unusual.
        ROUND(
            (pr.base_cost - ps.avg_cost) / NULLIF(ps.stddev_cost, 0),
            2
        ) AS z_score
    FROM procedures pr
        JOIN procedure_stats ps ON pr.description = ps.description
)
SELECT
    patient,
    encounter,
    procedure_name,
    base_cost,
    procedure_avg_cost,
    procedure_stddev,
    z_score,
    -- humanise the flag so stakeholders reading a report don't need to
    -- interpret z-scores themselves — translate stats into plain language
    CASE
        WHEN z_score > 2 THEN 'High Outlier'
        WHEN z_score < -2 THEN 'Low Outlier'
        ELSE 'Within Normal Range'
    END AS outlier_flag
FROM flagged_procedures
WHERE ABS(z_score) > 2
ORDER BY ABS(z_score) DESC;



-- Finding outliers is step one. Understanding *where* they cluster is step two
-- and usually the more actionable insight. A payer concentration suggests a
-- billing or contract issue. An encounter class concentration suggests a
-- workflow or coding problem. An age group concentration may indicate a
-- clinical pattern worth investigating with the medical team.
-- We build on the flagged_procedures logic from 5b via CTE chaining —
-- keeping the outlier definition in one place so it's easy to adjust the
-- threshold (e.g., change 2 to 3) without hunting through multiple queries.
WITH procedure_stats AS (
    SELECT description,
        AVG(base_cost) AS avg_cost,
        STDDEV_POP(base_cost) AS stddev_cost
    FROM procedures
    GROUP BY description
    HAVING COUNT(*) > 5
),
flagged_procedures AS (
    SELECT pr.patient,
        pr.encounter,
        pr.description AS procedure_name,
        pr.base_cost,
        ROUND(
            (pr.base_cost - ps.avg_cost) / NULLIF(ps.stddev_cost, 0),
            2
        ) AS z_score
    FROM procedures pr
        JOIN procedure_stats ps ON pr.description = ps.description
    WHERE ABS(
            (pr.base_cost - ps.avg_cost) / NULLIF(ps.stddev_cost, 0)
        ) > 2
)
SELECT -- payer dimension
    py.name AS payer_name,
    -- encounter class dimension (inpatient, outpatient, emergency, etc.)
    e.encounter_class AS encounter_class,
    -- age group dimension — same bands as Objective 4 for consistency across
    -- the project; always use the same age bucketing throughout a project or
    -- your dashboards will produce contradictory numbers
    CASE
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
    COUNT(*) AS outlier_count,
    ROUND(AVG(fp.base_cost)::NUMERIC, 2) AS avg_outlier_cost,
    ROUND(AVG(fp.z_score)::NUMERIC, 2) AS avg_z_score,
    -- what share of this payer/class/age group's procedures are outliers?
    -- a payer with 500 procedures and 400 outliers is a much bigger problem
    -- than a payer with 10,000 procedures and 400 outliers
    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS pct_of_all_outliers
FROM flagged_procedures fp
    JOIN encounters e ON fp.encounter = e.encounter_id
    JOIN patients p ON fp.patient = p.id
    JOIN payers py ON e.payer = py.id
GROUP BY py.name,
    e.encounter_class,
    age_group
ORDER BY outlier_count DESC;
