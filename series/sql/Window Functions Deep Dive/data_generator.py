"""Generate synthetic sales data for the Window Functions Deep Dive video.

Produces a single sales.csv with one row per sale, spread across employees
and departments over several months, so it can drive every example in the
video (ranking, LAG/LEAD, running totals, moving averages).
"""

import csv
import random
from datetime import date, timedelta
from pathlib import Path

from faker import Faker

fake = Faker()
Faker.seed(42)
random.seed(42)

OUTPUT_PATH = Path(__file__).parent / "sales.csv"

DEPARTMENTS = ["Electronics", "Home & Garden", "Apparel"]
EMPLOYEES_PER_DEPARTMENT = 4
SALES_PER_EMPLOYEE = 8
START_DATE = date(2026, 1, 5)
DAYS_BETWEEN_SALES = 9

rows = []
sale_id = 1

for department in DEPARTMENTS:
    employees = [fake.name() for _ in range(EMPLOYEES_PER_DEPARTMENT)]
    for employee_name in employees:
        sale_date = START_DATE
        for i in range(SALES_PER_EMPLOYEE):
            sale_amount = round(random.uniform(150, 2500), 2)
            rows.append(
                {
                    "sale_id": sale_id,
                    "employee_name": employee_name,
                    "department": department,
                    "sale_date": sale_date.isoformat(),
                    "sale_amount": sale_amount,
                }
            )
            sale_id += 1
            sale_date += timedelta(days=DAYS_BETWEEN_SALES + random.randint(-2, 2))

# Force a tie between the top two sales in one department to demo RANK vs. DENSE_RANK.
electronics_sales = [r for r in rows if r["department"] == "Electronics"]
electronics_sales.sort(key=lambda r: r["sale_amount"], reverse=True)
electronics_sales[1]["sale_amount"] = electronics_sales[0]["sale_amount"]

with OUTPUT_PATH.open("w", newline="") as f:
    writer = csv.DictWriter(
        f, fieldnames=["sale_id", "employee_name", "department", "sale_date", "sale_amount"]
    )
    writer.writeheader()
    writer.writerows(rows)

print(f"Wrote {len(rows)} rows to {OUTPUT_PATH}")
