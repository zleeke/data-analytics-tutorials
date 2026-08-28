"""
Generates synthetic sales data for the "Looking Up a Value Without Merging!" video.

Creates two CSVs in this same folder:
- product_dimension.csv: 15 products (Product ID, Product Name, Category, Unit Price)
- sales_fact.csv: 5000 sales transactions referencing products by text Product Name
  (the repeated text is intentional -- it's the exact "problem" the video solves)
"""

import random
from pathlib import Path

import pandas as pd
from faker import Faker

Faker.seed(42)
random.seed(42)
fake = Faker()

OUTPUT_DIR = Path(__file__).parent

NUM_PRODUCTS = 15
NUM_SALES = 5000

# Curated, realistic product catalog (Faker has no built-in "product name" provider)
PRODUCTS = [
    ("Wireless Mouse", "Electronics", 24.99),
    ("Mechanical Keyboard", "Electronics", 79.99),
    ("27in Monitor", "Electronics", 219.99),
    ("USB-C Docking Station", "Electronics", 129.99),
    ("Noise Cancelling Headphones", "Electronics", 159.99),
    ("Ergonomic Office Chair", "Furniture", 249.99),
    ("Standing Desk", "Furniture", 399.99),
    ("Filing Cabinet", "Furniture", 149.99),
    ("Desk Lamp", "Furniture", 34.99),
    ("Printer Paper (Case)", "Office Supplies", 42.50),
    ("Ballpoint Pens (Box of 50)", "Office Supplies", 12.99),
    ("Sticky Notes (Pack of 12)", "Office Supplies", 8.49),
    ("Whiteboard Markers (Set of 8)", "Office Supplies", 9.99),
    ("Laser Printer", "Electronics", 189.99),
    ("Shredder", "Office Supplies", 64.99),
]

assert len(PRODUCTS) == NUM_PRODUCTS

# --- Product dimension table ---
product_rows = [
    {
        "Product ID": product_id,
        "Product Name": name,
        "Category": category,
        "Unit Price": unit_price,
    }
    for product_id, (name, category, unit_price) in enumerate(PRODUCTS, start=1)
]
product_df = pd.DataFrame(product_rows)
product_df.to_csv(OUTPUT_DIR / "product_dimension.csv", index=False)

# --- Sales fact table ---
sales_rows = []
for order_id in range(1, NUM_SALES + 1):
    name, _category, unit_price = random.choice(PRODUCTS)
    quantity = random.randint(1, 10)
    sales_rows.append(
        {
            "Order ID": order_id,
            "Order Date": fake.date_between(start_date="-1y", end_date="today"),
            "Customer Name": fake.name(),
            "Product Name": name,
            "Quantity": quantity,
            "Total Amount": round(quantity * unit_price, 2),
        }
    )
sales_df = pd.DataFrame(sales_rows)
sales_df.to_csv(OUTPUT_DIR / "sales_fact.csv", index=False)

print(f"Wrote {len(product_df)} rows to product_dimension.csv")
print(f"Wrote {len(sales_df)} rows to sales_fact.csv")
