CREATE OR REPLACE TABLE employee_schedules AS
SELECT *
FROM read_csv_auto('series/sql/How to Do a Relative Lookup/employee_schedule.csv', header = true);

CREATE OR REPLACE TABLE task_completions AS
SELECT *
FROM read_csv_auto('series/sql/How to Do a Relative Lookup/task_completions.csv', header = true);

CREATE OR REPLACE TABLE employees AS
SELECT *
FROM read_csv_auto('/Users/zanderleeke/Desktop/Git/data-analytics-tutorials/series/sql/Recursive CTE for Hierarchical Data/employees.csv', header = true);

CREATE OR REPLACE TABLE sales AS
SELECT *
FROM read_csv_auto('/Users/zanderleeke/Desktop/Git/data-analytics-tutorials/series/sql/Window Functions Deep Dive/sales.csv', header = true);