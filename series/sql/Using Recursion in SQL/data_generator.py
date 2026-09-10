"""
Generates synthetic org-chart data for the "Recursive CTE for Hierarchical Data" video.

Creates employees.csv in this same folder with one row per employee:
employee_id, employee_name, department, hire_date, leader_id

Every row stores only the employee's DIRECT leader (leader_id), which is what the
recursive CTE in the video walks up. Directors are the top of the chart, so their
leader_id is empty (NULL once loaded into DuckDB). The employee's level (Director,
Manager, Supervisor, Front Line) is intentionally left out of the CSV - that's what
the recursive CTE in the video calculates.

Org structure - round robin assignment keeps spans of control even:
-   3 directors   (top of chart, no leader)
-   6 managers    -> 2 per director
-  18 supervisors -> 3 per manager
- 100 front-line  -> 5-6 per supervisor
"""

from datetime import date
from pathlib import Path

import pandas as pd
from faker import Faker

Faker.seed(42)
fake = Faker()

OUTPUT_DIR = Path(__file__).parent

NUM_DIRECTORS = 3
NUM_MANAGERS = 6
NUM_SUPERVISORS = 18
NUM_FRONT_LINE = 100

# One department per director's org; everyone inherits it from the top of their chain
DEPARTMENTS = ["Claims", "Underwriting", "Customer Service"]

# Hire date windows by level so tenure loosely increases with seniority
HIRE_WINDOWS = {
    "Director": (date(2006, 1, 1), date(2014, 12, 31)),
    "Manager": (date(2010, 1, 1), date(2018, 12, 31)),
    "Supervisor": (date(2014, 1, 1), date(2022, 12, 31)),
    "Front Line": (date(2019, 1, 1), date(2026, 8, 31)),
}


def make_people(level, count, id_start):
    """Create `count` employees of one level with sequential IDs (EMP001, EMP002, ...)."""
    start, end = HIRE_WINDOWS[level]
    return [
        {
            "employee_id": f"EMP{n:03d}",
            "employee_name": fake.unique.name(),
            "level": level,
            "department": None,  # filled in when leaders are assigned
            "hire_date": fake.date_between(start_date=start, end_date=end),
            "leader_id": None,
        }
        for n in range(id_start, id_start + count)
    ]


# IDs are assigned in blocks so a leader's ID is always lower than their reports',
# which makes the hierarchy easy to eyeball in the raw data.
directors = make_people("Director", NUM_DIRECTORS, 1)
managers = make_people("Manager", NUM_MANAGERS, NUM_DIRECTORS + 1)
supervisors = make_people("Supervisor", NUM_SUPERVISORS, NUM_DIRECTORS + NUM_MANAGERS + 1)
front_line = make_people(
    "Front Line", NUM_FRONT_LINE, NUM_DIRECTORS + NUM_MANAGERS + NUM_SUPERVISORS + 1
)

for i, director in enumerate(directors):
    director["department"] = DEPARTMENTS[i]


def assign_reports(reports, leaders):
    """Round robin: report i goes to leader i % len(leaders), inheriting department."""
    for i, report in enumerate(reports):
        leader = leaders[i % len(leaders)]
        report["leader_id"] = leader["employee_id"]
        report["department"] = leader["department"]


assign_reports(managers, directors)      # exactly 2 managers per director
assign_reports(supervisors, managers)    # exactly 3 supervisors per manager
assign_reports(front_line, supervisors)  # 5-6 employees per supervisor

df = pd.DataFrame(directors + managers + supervisors + front_line)

csv_path = OUTPUT_DIR / "employees.csv"
df.drop(columns="level").to_csv(csv_path, index=False)

print(f"Wrote {len(df)} rows to {csv_path}\n")
print(df["level"].value_counts().to_string())

# Verify spans of control came out even
leader_levels = df.set_index("employee_id")["level"]
span_counts = (
    df[df["leader_id"].notna()]
    .assign(leader_level=lambda d: d["leader_id"].map(leader_levels))
    .groupby(["leader_level", "leader_id"])
    .size()
)
print("\nDirect reports per leader:")
print(span_counts.groupby("leader_level").agg(["min", "max", "count"]).to_string())

# To load the CSV into the shared DuckDB database (e.g. via DBCode in VS Code):
#   CREATE OR REPLACE TABLE main.employees AS
#   SELECT * FROM read_csv_auto('series/sql/Recursive CTE for Hierarchical Data/employees.csv');
