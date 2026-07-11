-- OBJECTIVE 2: COST & COVERAGE INSIGHTS
-- a. How many encounters had zero payer coverage, and what percentage of total encounters does this represent?
-- b. What are the top 10 most frequent procedures performed and the average base cost for each?
-- c. What are the top 10 procedures with the highest average base cost and the number of times they were performed?
-- d. What is the average total claim cost for encounters, broken down by payer?
SELECT COUNT(*) AS total_encounters,
    SUM(
        CASE
            WHEN payer_coverage = 0 THEN 1
            ELSE 0
        END
    ) AS zero_payer_coverage_encounters,
    ROUND(
        SUM(
            CASE
                WHEN payer_coverage = 0 THEN 1
                ELSE 0
            END
        )::decimal / COUNT(*) * 100,
        2
    ) AS percent_of_total_encounters
FROM encounters;

SELECT "description" AS procedure_description,
-- this query is optimized to meet the demands of the sub-objectives 'b' and 'c' 
-- by aggregating the data based on the procedure description, counting the total occurrences of each procedure, and calculating the average base cost.
-- The results are then ordered by the total number of procedures performed in descending order, allowing for easy identification of the most frequently performed procedures. 
-- Additionally, a limit is applied to return only the top 10 procedures, providing a focused view of the most relevant data for analysis.
    COUNT(*) AS total_procedures_performed,
    ROUND(AVG(base_cost), 2) AS average_base_cost
FROM procedures
GROUP BY "description"
ORDER BY total_procedures_performed DESC -- ORDERY BY average_base_cost DESC (to obtain the top 10 procedures with the highest average base cost, I would change the ORDER BY clause to order by average_base_cost in descending order)
LIMIT 10;


SELECT -- this query is designed to provide insights into the average total claim cost for encounters, categorized by payer. 
    -- By grouping the data based on the payer and calculating the average total claim cost for each group, 
    -- it allows for a clear comparison of costs across different payers. The results are rounded to two decimal 
    -- places for better readability and precision in financial reporting.
    payer,
    ROUND(
        AVG(total_claim_cost),
        2
    ) AS average_total_claim_cost
FROM encounters
GROUP BY payer;