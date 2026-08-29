-- Run from the repository root:
-- duckdb series/sql/data/analytics.duckdb < series/sql/data/init.sql

CREATE OR REPLACE TABLE employee_schedules AS
SELECT *
FROM read_csv_auto("/Users/zanderleeke/Desktop/Git/data-analytics-tutorials/series/sql/Comparing Scheduled Work with Completed Work/employee_schedule.csv", header = true);

CREATE OR REPLACE TABLE task_completions AS
SELECT *
FROM read_csv_auto("/Users/zanderleeke/Desktop/Git/data-analytics-tutorials/series/sql/Comparing Scheduled Work with Completed Work/task_completions.csv", header = true);
