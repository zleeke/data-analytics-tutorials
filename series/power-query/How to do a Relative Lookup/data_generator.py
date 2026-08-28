"""
Generates synthetic workforce data for the "How to Do a Relative Lookup" video.

Creates two CSVs in this same folder:
- employee_schedule.csv: one row per scheduled activity (Employee ID, Schedule Date,
  Scheduled Activity, Start Time, End Time)
- task_completions.csv: one row per completed task (Employee ID, Task ID, Completed At)

Employees are expected to complete ~5 tasks/hour. Each employee is assigned a
performance factor so some consistently over-perform and some under-perform.
"""

import random
from datetime import datetime, timedelta
from pathlib import Path

import pandas as pd
from faker import Faker

Faker.seed(42)
random.seed(42)
fake = Faker()

OUTPUT_DIR = Path(__file__).parent

NUM_EMPLOYEES = 12
SCHEDULE_YEAR = 2026
SCHEDULE_MONTH = 7  # July 2026
EXPECTED_TASKS_PER_HOUR = 5

SHIFT_START_HOUR = 8  # 8:00 AM
ACTIVITY_POOL = [
    "Customer Calls",
    "Order Processing",
    "Data Entry",
    "Email Support",
    "Inventory Audit",
    "Quality Review",
]

EMPLOYEE_IDS = [f"EMP{n:03d}" for n in range(1, NUM_EMPLOYEES + 1)]

# Assign each employee a consistent performance factor so patterns show up
# clearly across the month: some under-perform, most are average, some over-perform.
PERFORMANCE_TIERS = (
    [("under", random.uniform(0.5, 0.75)) for _ in range(3)]
    + [("average", random.uniform(0.85, 1.15)) for _ in range(6)]
    + [("over", random.uniform(1.25, 1.6)) for _ in range(3)]
)
random.shuffle(PERFORMANCE_TIERS)
employee_performance = dict(zip(EMPLOYEE_IDS, PERFORMANCE_TIERS))

# --- Build the list of weekdays in July 2026 ---
first_day = datetime(SCHEDULE_YEAR, SCHEDULE_MONTH, 1)
schedule_dates = []
current_day = first_day
while current_day.month == SCHEDULE_MONTH:
    if current_day.weekday() < 5:  # Monday-Friday only
        schedule_dates.append(current_day.date())
    current_day += timedelta(days=1)

schedule_rows = []
task_rows = []
task_counter = 1

for employee_id in EMPLOYEE_IDS:
    _tier, performance_factor = employee_performance[employee_id]

    for schedule_date in schedule_dates:
        # Split an 8-hour shift into 3 activity blocks of varying length (hours)
        block_lengths = random.choice([[3, 2, 3], [2, 3, 3], [3, 3, 2]])
        activities = random.sample(ACTIVITY_POOL, k=3)

        block_start = datetime.combine(
            schedule_date, datetime.min.time()
        ) + timedelta(hours=SHIFT_START_HOUR)

        for activity, length_hours in zip(activities, block_lengths):
            block_end = block_start + timedelta(hours=length_hours)

            schedule_rows.append(
                {
                    "Employee ID": employee_id,
                    "Schedule Date": schedule_date,
                    "Scheduled Activity": activity,
                    "Start Time": block_start,
                    "End Time": block_end,
                }
            )

            # Generate completed tasks for this block based on expected pace,
            # the employee's performance factor, and some day-to-day jitter.
            expected_tasks = length_hours * EXPECTED_TASKS_PER_HOUR * performance_factor
            actual_tasks = max(0, round(random.gauss(expected_tasks, expected_tasks * 0.1)))

            for _ in range(actual_tasks):
                completed_at = fake.date_time_between_dates(
                    datetime_start=block_start, datetime_end=block_end
                )
                task_rows.append(
                    {
                        "Employee ID": employee_id,
                        "Task ID": f"TASK{task_counter:06d}",
                        "Completed At": completed_at,
                    }
                )
                task_counter += 1

            block_start = block_end

schedule_df = pd.DataFrame(schedule_rows).sort_values(
    ["Employee ID", "Start Time"]
)
task_df = pd.DataFrame(task_rows).sort_values(["Completed At"])

schedule_df.to_csv(OUTPUT_DIR / "employee_schedule.csv", index=False)
task_df.to_csv(OUTPUT_DIR / "task_completions.csv", index=False)

print(f"Wrote {len(schedule_df)} rows to employee_schedule.csv")
print(f"Wrote {len(task_df)} rows to task_completions.csv")