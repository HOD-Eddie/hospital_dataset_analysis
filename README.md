# Hospital Analytics: Uncovering Patient, Cost & Utilization Trends with SQL

## 1. Introduction

Hospitals generate enormous amounts of operational data every day — admissions, discharges, procedures, claims, readmissions — but turning that raw data into decisions is a different challenge entirely. This project puts on the hat of a Data/Analytics Consultant tasked with digging into a hospital's patient records to answer the kinds of questions an executive team would actually care about: How busy are we, and when? Are our costs under control? Are patients coming back too soon after being discharged? Which patients and procedures need the most attention?

Rather than running isolated queries for their own sake, this project is organized around five clear business objectives — **Encounters Overview**, **Cost & Coverage Insights**, **Patient Behavior Analysis**, **Patient Demographics & Procedure Patterns**, and **Procedure Cost Outlier Detection** — each broken into specific sub-questions, written entirely in SQL, and visualized to make the findings easy to communicate to a non-technical audience.

## 2. Background

The dataset used for this project is the **Hospital Patient Records** dataset from **Maven Analytics'** Data Playground: https://mavenanalytics.io/data-playground/hospital-patient-records

It contains synthetic (but realistic) data on roughly 1,000 patients of a Massachusetts General Hospital-style facility, spanning **2011–2022**, generated using the Synthea synthetic patient simulator. Because the data is synthetic, it's free of any real patient privacy concerns while still behaving like a genuine electronic health record (EHR) extract.

The database is organized around several relational tables, including:

- **`patients`** — demographic details (birthdate, gender, race, ethnicity, location, etc.)
- **`encounters`** — individual hospital visits/admissions, including start/stop times, encounter class (ambulatory, outpatient, wellness, urgent care, emergency, inpatient), payer, and total claim cost
- **`procedures`** — procedures performed during encounters, including a description and base cost
- **`payers`** — insurance payer/provider information (Medicare, Medicaid, private insurers, no insurance, etc.)

This relational structure — patients linked to encounters, encounters linked to procedures and payers — made it possible to move from simple counts to layered, multi-table analysis addressing real hospital operations questions.

## 3. Tools I Used

- **MySQL** — the database engine and SQL dialect used to load the data and write every query (window functions, CTEs, aggregates, date/time functions, `STDDEV_POP`, etc.)
- **SQL** — the primary language for the entire analysis; every insight in this project was derived directly from SQL queries, not a separate BI tool
- **VS Code** — used to write, organize, and document the `.sql` files, with each objective kept in its own script for clarity
- **Data visualization tool (charts)** — used to turn raw query outputs into the visuals featured throughout the analysis
- **Git / GitHub** — for version control and to host this project

## 4. The Analysis

Each objective below builds on a specific business question, with the SQL query, a brief explanation of the approach, and the resulting visualization.

### Objective 1 — Encounters Overview

**a. How many total encounters occurred each year, and what percentage belonged to each encounter class?**

```sql
SELECT EXTRACT(YEAR FROM encounter_start_time) AS encounter_year,
    count(*) AS total_encounters,
    encounter_class,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(
            PARTITION BY EXTRACT(YEAR FROM encounter_start_time)
        ),
        2
    ) AS percentage_of_total_encounters
FROM encounters
GROUP BY encounter_year, encounter_class
ORDER BY encounter_year ASC, percentage_of_total_encounters ASC;
```

A window function (`SUM(COUNT(*)) OVER (PARTITION BY ...)`) was used here so that each encounter class's share of the total could be calculated *within* its own year, without a separate self-join.

![Total encounters and encounter class breakdown per year](assets/query_1_a.png)

Encounter volume and the mix of encounter classes (ambulatory, outpatient, wellness, urgent care, emergency, inpatient) both shifted noticeably across the years covered by the dataset, with certain classes consistently making up a larger share of yearly activity than others.

I also confirmed what percentage of encounters lasted over versus under 24 hours, which helps distinguish routine visits from extended inpatient stays.

---

### Objective 2 — Cost & Coverage Insights

**b. What are the top 10 most frequent procedures performed, and their average base cost?**

```sql
SELECT "description" AS procedure_description,
    COUNT(*) AS total_procedures_performed,
    ROUND(AVG(base_cost), 2) AS average_base_cost
FROM procedures
GROUP BY "description"
ORDER BY total_procedures_performed DESC
LIMIT 10;
```

![Top 10 most frequent procedures and their average base cost](assets/query_2_b.png)

The most *common* procedures turned out to be routine, low-cost services rather than major interventions — a useful baseline before looking at cost outliers later in the project. This query also directly answers what the top 10 *highest average cost* procedures are, simply by re-ordering on `average_base_cost` instead of frequency.

I also examined how many encounters had **zero payer coverage** (i.e., costs the patient or hospital absorbed with no insurance contribution), and the **average total claim cost broken down by payer**, to see which payers were associated with higher- or lower-cost encounters on average.

---

### Objective 3 — Patient Behavior Analysis

**b. How many patients were readmitted within 30 days of a previous encounter, and which patients had the most readmissions?**

```sql
SELECT patient,
    COUNT(*) AS number_of_ecounters
FROM encounters
GROUP BY patient
ORDER BY number_of_ecounters DESC
LIMIT 10;
```

![Top 10 patients with the most encounters/readmissions](assets/query_3_b.png)

A self-join on the `encounters` table (matching each patient against their own later encounters within a 30-day window) surfaced readmission patterns, and a small group of patients accounted for a disproportionately high number of total visits — the kind of insight a care management team would want flagged for follow-up. I also tracked how many **unique patients were admitted each quarter**, to see how admission volume trended over time rather than just year over year.

---

### Objective 4 — Patient Demographics & Procedure Patterns

**a. How does procedure frequency vary across patient age groups?**

```sql
SELECT CASE
        WHEN EXTRACT(YEAR FROM AGE(p.birthdate)) BETWEEN 0 AND 17 THEN '0-17 (Paediatric)'
        WHEN EXTRACT(YEAR FROM AGE(p.birthdate)) BETWEEN 18 AND 34 THEN '18-34 (Young Adult)'
        WHEN EXTRACT(YEAR FROM AGE(p.birthdate)) BETWEEN 35 AND 54 THEN '35-54 (Middle-Aged)'
        WHEN EXTRACT(YEAR FROM AGE(p.birthdate)) BETWEEN 55 AND 74 THEN '55-74 (Older Adult)'
        ELSE '75+ (Aged)'
    END AS age_group,
    COUNT(pr.encounter) AS total_procedures,
    COUNT(DISTINCT pr.patient) AS unique_patients,
    ROUND(COUNT(pr.encounter)::NUMERIC / NULLIF(COUNT(DISTINCT pr.patient), 0), 2) AS avg_procedures_per_patient
FROM procedures pr
    JOIN patients p ON pr.patient = p.id
GROUP BY age_group
ORDER BY total_procedures DESC;
```

![Procedure frequency across patient age groups](assets/query_4_a.png)

Using `avg_procedures_per_patient` rather than raw totals prevented larger age groups from misleadingly appearing more "procedure-heavy" simply because they contained more patients.

**b. Are there differences in the types of procedures performed between male and female patients?**

![Procedure type differences by gender](assets/query_4_b.png)

Calculating each procedure's share **within its own gender's total** (`pct_of_gender_total`) — using a two-CTE approach (`gender_procedure_counts` and `gender_totals`) — made the comparison fair regardless of how many male versus female patients existed in the dataset.

**c. Do certain procedures cluster around specific age bands?**

![Top procedures ranked within each age band](assets/query_4_c.png)

Using `RANK()` partitioned by age group surfaced the top 3 procedures per age band cleanly, even in the presence of ties — revealing that certain procedures do concentrate heavily in specific life stages, consistent with real-world clinical expectations.

---

### Objective 5 — Procedure Cost Outlier Detection

**a. For each procedure type, what are the average and standard deviation of base cost?**

```sql
SELECT pr.description AS procedure_name,
    COUNT(*) AS total_instances,
    ROUND(AVG(pr.base_cost)::NUMERIC, 2) AS avg_base_cost,
    ROUND(STDDEV_POP(pr.base_cost)::NUMERIC, 2) AS stddev_base_cost,
    ROUND(MIN(pr.base_cost)::NUMERIC, 2) AS min_cost,
    ROUND(MAX(pr.base_cost)::NUMERIC, 2) AS max_cost,
    ROUND(100.0 * STDDEV_POP(pr.base_cost) / NULLIF(AVG(pr.base_cost), 0), 2) AS cost_variability_pct
FROM procedures pr
GROUP BY pr.description
HAVING COUNT(*) > 5
ORDER BY stddev_base_cost DESC;
```

![Average, standard deviation, and cost variability by procedure type](assets/query_5_a.png)

This established the "normal" cost baseline per procedure type — a necessary first step, since you can't flag an *abnormal* cost without first defining what's normal for that specific procedure.

Building on this baseline, individual procedure instances were scored with a **z-score** (`(cost - avg_cost) / stddev_cost`) and flagged as **High Outlier**, **Low Outlier**, or **Within Normal Range** whenever they deviated more than 2 standard deviations from their procedure's average — applying the empirical 68-95-99.7 rule to catch the roughly top/bottom 2.5% of unusual cases.

**c. Are cost outliers concentrated among specific payers, encounter classes, or age groups?**

![Outlier concentration by payer, encounter class, and age group](assets/query_5_c.png)

Chaining the outlier-flagging CTE into a further breakdown by payer, encounter class, and age group showed that outliers were **not evenly spread** — certain payers and encounter classes accounted for a disproportionate share of unusually priced procedures, which is exactly the kind of pattern a hospital's revenue cycle or billing team would want investigated.

## 5. What I Learned

Working through these five objectives reinforced and deepened several core SQL concepts:

- **Window Functions** — `SUM(...) OVER (PARTITION BY ...)` and `RANK() OVER (PARTITION BY ... ORDER BY ...)` made it possible to compute "share of total" and "top N per group" calculations without resorting to repeated self-joins or subqueries.
- **CTEs (Common Table Expressions)** — Objectives 4 and 5 relied heavily on chained CTEs (e.g., `gender_procedure_counts` → `gender_totals`, and `procedure_stats` → `flagged_procedures`) to break complex, multi-step logic into named, readable, and reusable building blocks.
- **Self-Joins** — Detecting 30-day readmissions required joining the `encounters` table to itself on matching patients with a bounded date difference, a pattern that's broadly useful anytime you need to compare rows within the same table.
- **Date/Time Functions** — `EXTRACT(YEAR/QUARTER FROM ...)`, `AGE()`, and interval arithmetic (`+ INTERVAL '30 days'`) were essential for turning raw timestamps into meaningful year, quarter, age, and duration groupings.
- **Statistical SQL Functions** — `STDDEV_POP()` combined with z-score calculations showed how "normal" ranges can be defined *per category* rather than applied as one blanket rule across the entire dataset — apples stay with apples.
- **Conditional Aggregation** — `CASE WHEN` inside both `SELECT` and aggregate functions (e.g., bucketing ages into clinical bands, or counting zero-coverage encounters) was central to reshaping raw rows into decision-ready categories.
- **Normalizing Comparisons** — Using percentages and per-patient averages (rather than raw counts) repeatedly proved necessary to make fair comparisons across groups of very different sizes — whether age bands, genders, or payers.
- **Query Design as Iteration** — Each objective's sub-questions built on one another: establishing a baseline (e.g., average procedure cost) before hunting for what deviates from it (e.g., outliers) is a pattern that shows up constantly in real analytics work.

## 6. Conclusion

This project moved beyond isolated SQL syntax practice into using SQL end-to-end to answer the kinds of layered, real-world questions a hospital's executive and operations teams would actually ask. A few high-level takeaways stood out:

- **Encounter volume and mix shift over time**, and tracking both the raw counts *and* the class-level percentage breakdown per year gives a much fuller operational picture than total volume alone.
- **Cost and frequency don't tell the same story.** The most frequently performed procedures were not the most expensive ones, and the procedures with the highest average cost were not necessarily the most common — both cuts of the data are needed to understand where money and resources are actually going.
- **A small subset of patients drives a disproportionate share of visits and readmissions**, which is exactly the kind of population a care management or case management program would want to prioritize.
- **Demographics matter for utilization.** Procedure volume and type varied meaningfully across age groups and between genders, and normalizing by population size (rather than relying on raw counts) was essential to drawing fair conclusions.
- **Outliers are only meaningful relative to their own baseline.** A z-score approach — comparing each procedure instance to its *own* procedure type's average and standard deviation — surfaced genuinely unusual costs, and cross-referencing those outliers against payer, encounter class, and age group pointed toward specific, actionable areas (billing, workflow, or clinical review) worth investigating further.

Overall, this project provided hands-on, practical experience with the SQL techniques (window functions, CTEs, self-joins, statistical aggregation) that show up constantly in real healthcare and business analytics work — while producing genuinely useful, decision-ready insights along the way.
