CREATE OR REPLACE TABLE employee_schedules AS
SELECT *
FROM read_csv_auto('series/sql/How to Do a Relative Lookup/employee_schedule.csv', header = true);

CREATE OR REPLACE TABLE task_completions AS
SELECT *
FROM read_csv_auto('series/sql/How to Do a Relative Lookup/task_completions.csv', header = true);