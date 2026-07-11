-- Connect to database (MySQL only)
USE hospital_db;

-- OBJECTIVE 1: ENCOUNTERS OVERVIEW

-- a. How many total encounters occurred each year?

-- b. For each year, what percentage of all encounters belonged to each encounter class
-- (ambulatory, outpatient, wellness, urgent care, emergency, and inpatient)?

-- c. What percentage of encounters were over 24 hours versus under 24 hours?

-- OBJECTIVE 2: COST & COVERAGE INSIGHTS

-- a. How many encounters had zero payer coverage, and what percentage of total encounters does this represent?

-- b. What are the top 10 most frequent procedures performed and the average base cost for each?

-- c. What are the top 10 procedures with the highest average base cost and the number of times they were performed?

-- d. What is the average total claim cost for encounters, broken down by payer?

-- OBJECTIVE 3: PATIENT BEHAVIOR ANALYSIS

-- a. How many unique patients were admitted each quarter over time?

-- b. How many patients were readmitted within 30 days of a previous encounter?

-- c. Which patients had the most readmissions?

-- OBJECTIVE 4: PATIENT DEMOGRAPHICS & PROCEDURE PATTERNS

-- a. How does procedure frequency vary across patient age groups (e.g., 0-17, 18-34, 35-54, 55-74, 75+)?

-- b. Are there differences in the types of procedures performed between male and female patients?

-- c. Do certain procedures cluster around specific age bands, and if so, which ones stand out the most?

-- OBJECTIVE 5: PROCEDURE COST OUTLIER DETECTION

-- a. For each procedure type, what is the average and standard deviation of base cost?

-- b. Which individual procedure instances deviate the most (e.g., more than 2 standard deviations) from the average cost for their procedure type?

-- c. Are cost outliers concentrated among specific payers, encounter classes, or patient age groups?
