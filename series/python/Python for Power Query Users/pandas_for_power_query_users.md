# Pandas for Power Query Users

A practical reference for analysts moving from Power Query M to pandas. The examples use a `DataFrame` named `df` and assume pandas has been imported:

```python
import pandas as pd
from pathlib import Path
```

## Table of Contents

- [Power Query to pandas Quick Map](#power-query-to-pandas-quick-map)
- [The Mental Model](#the-mental-model)
- [Python Function Basics](#python-function-basics)
- [1. Get Data From a Folder or File](#1-get-data-from-a-folder-or-file)
    - [`Folder.Files()` -> `pathlib.Path.glob()` or `rglob()`](#folderfiles---pathlibpathglob-or-rglob)
    - [`Csv.Document()` -> `pd.read_csv()`](#csvdocument---pdread_csv)
    - [`Excel.Workbook()` -> `pd.read_excel()` and `pd.ExcelFile()`](#excelworkbook---pdread_excel-and-pdexcelfile)
- [2. Set Headers and Data Types](#2-set-headers-and-data-types)
    - [`Table.Skip()` -> `skiprows`](#tableskip---skiprows)
    - [Dynamically skip different numbers of junk rows](#dynamically-skip-different-numbers-of-junk-rows)
    - [`Table.PromoteHeaders()` -> `header=0` or assign columns manually](#tablepromoteheaders---header0-or-assign-columns-manually)
    - [`Table.TransformColumnTypes()` -> `astype()` and `pd.to_datetime()`](#tabletransformcolumntypes---astype-and-pddatetime)
- [3. Add and Transform Columns](#3-add-and-transform-columns)
    - [`Table.AddColumn()` -> assignment or `assign()`](#tableaddcolumn---assignment-or-assign)
    - [`Table.TransformColumns()` -> Series methods, `map()`, `replace()`, and `apply()`](#tabletransformcolumns---series-methods-map-replace-and-apply)
    - [Text extraction](#text-extraction---strsplit-strpartition-and-strextract)
    - [Fill down and fill up](#fill-down-and-fill-up)
    - [`Table.ReplaceValue()` -> `replace()`, `mask()`, and string methods](#tablereplacevalue---replace-mask-and-string-methods)
- [4. Filter and Select Columns and Rows](#4-filter-and-select-columns-and-rows)
    - [`Table.SelectRows()` -> Boolean filtering or `query()`](#tableselectrows---boolean-filtering-or-query)
    - [Filter rows by the type of a column value](#filter-rows-by-the-type-of-a-column-value)
    - [`Table.RenameColumns()` -> `.rename(columns={...})`](#tablerenamecolumns---renamecolumns)
    - [`Table.SelectColumns()` -> column-list selection](#tableselectcolumns---column-list-selection)
    - [`Table.ReorderColumns()` -> column-list selection](#tablereordercolumns---column-list-selection)
    - [Additional row-cleaning functions](#additional-row-cleaning-functions)
- [5. Join With Other Tables](#5-join-with-other-tables)
    - [`Table.NestedJoin()` -> `merge()`](#tablenestedjoin---merge)
    - [`Table.ExpandTableColumn()` -> select columns after `merge()`](#tableexpandtablecolumn---select-columns-after-merge)
- [6. Validate and Save the Output](#6-validate-and-save-the-output)
    - [Save to CSV](#save-to-csv)
    - [Save to Excel](#save-to-excel)
    - [Save several DataFrames to one workbook](#save-several-dataframes-to-one-workbook)
- [7. A Complete Cleaning Pattern](#7-a-complete-cleaning-pattern)
- [Practice Advice](#practice-advice)

## Power Query to pandas Quick Map

| Power Query M | pandas equivalent |
|---|---|
| `Table.SelectRows()` | `df.loc[condition]`, `df.query()` |
| `Table.SelectColumns()` | `df[["col_a", "col_b"]]` |
| `Table.ReorderColumns()` | `df[column_order]` |
| `Table.TransformColumnTypes()` | `.astype()`, `pd.to_datetime()`, `pd.to_numeric()` |
| `Table.TransformColumns()` | `.str` methods, `.map()`, `.apply()`, `.replace()` |
| `Table.Skip()` | `skiprows=` or `df.iloc[n:]` |
| `Table.PromoteHeaders()` | `header=0` or `df.columns = df.iloc[0]` |
| `Table.NestedJoin()` | `.merge()` |
| `Folder.Files()` | `Path.glob()`, `Path.rglob()` |
| `Csv.Document()` | `pd.read_csv()` |
| `Excel.Workbook()` | `pd.read_excel()`, `pd.ExcelFile()` |
| `Table.ExpandTableColumn()` | Select columns after `.merge()` |
| `Table.AddColumn()` | `df["new"] = ...`, `.assign()` |
| `Table.ReplaceValue()` | `.replace()`, `.mask()`, `.str.replace()` |
| `Table.RenameColumns()` | `.rename(columns={...})` |
| `Text.BeforeDelimiter()` | `.str.split(delimiter, n=1).str[0]` |
| `Text.AfterDelimiter()` | `.str.partition(delimiter)[2]` |
| `Text.BetweenDelimiters()` | `.str.extract(pattern, expand=False)` |
| `Table.FillDown()` | `.ffill()` |
| `Table.FillUp()` | `.bfill()` |
| `Table.Distinct()` | `.drop_duplicates()` |
| `Table.Sort()` | `.sort_values()` |
| `Table.Group()` | `.groupby().agg()` |
| `Table.Transpose()` / unpivot | `.melt()` |
| Pivot operations | `.pivot()`, `.pivot_table()` |

## The Mental Model

Power Query evaluates a sequence of named steps. In pandas, you usually transform a `DataFrame` by calling methods and assigning the result back to a variable:

```python
# Power Query concept: PriorStepName -> NextStepName
# Most pandas methods return a new DataFrame, so assign the next step back to df.
df = df.drop_duplicates()
df = df.rename(columns={"Old Name": "new_name"})
```

A pandas operation may return a new `DataFrame` rather than changing the original. Prefer assigning the result back to `df` so the workflow is explicit. A `Series` is a single column; a `DataFrame` is the table.

Useful inspection commands while developing:

```python
df.head()
df.shape                  # (number_of_rows, number_of_columns)
df.columns.tolist()
df.info()
df.dtypes
```

Unlike Power Query, Python does not automatically show the result of every step. In a notebook, you must explicitly evaluate an expression that returns the data you want to inspect. For example, this displays the first five rows when it is the last expression in the cell:

```python
df.head()
```

In a Python script, a bare `df.head()` calculates the result but does not display it. Ask Python to show the result explicitly:

```python
# In a script, print() is needed because Python does not automatically display
# the result of an expression the way a Power Query preview does.
df = pd.read_excel("data/report.xlsx", sheet_name="Data")
print(df.head())
```

When working in a notebook, `display(df.head())` can produce a more readable table. The important habit is to inspect the result after each meaningful step while developing, much like selecting an applied step in Power Query:

```python
df = df.drop_duplicates()
print(df.head())

df = df.rename(columns={"Old Name": "new_name"})
print(df.head())
```

## Python Function Basics

A Power Query custom function accepts inputs, performs steps, and returns a result. A Python function follows the same broad idea:

| Power Query custom function | Python function |
|---|---|
| Function name | Function name after `def` |
| Function parameters | Names inside the parentheses |
| Function steps | Indented code inside the function |
| Function result | Value provided by `return` |
| Invoke the function | Call the function with parentheses |

Here is a small Python function that cleans one text value:

```python
# The indented lines belong to the function; Python uses indentation instead of
# a separate end keyword or a brace-delimited block.
def clean_text(value):
    cleaned_value = str(value).strip().title()
    return cleaned_value
```

The function is defined here, but its code does not run until you call it:

```python
# Defining a function stores the recipe. This call is what runs the recipe.
cleaned_name = clean_text("  alice smith  ")
print(cleaned_name)
# Alice Smith
```

`value` is a parameter. It is a placeholder for the value supplied when the function is called. The `return` statement sends the result back to the caller.

Power Query's equivalent idea would be similar to:

```powerquery
(value as text) as text => Text.Proper(Text.Trim(value))
```

For a pandas column, use the function on each value with `.apply()`:

```python
# apply() passes each cell value to clean_text and returns a new Series.
# It is the closest match here to invoking a Power Query function per value.
df["customer_name"] = df["customer_name"].apply(clean_text)
```

However, pandas string methods are usually preferred for common text cleaning because they work on the whole Series at once:

```python
# A backslash is not needed for this multi-line expression because the
# parentheses keep the expression open across lines.
# .str exposes pandas' vectorized string methods for an entire Series. The
# chained calls are successive transformations of the same column.
df["customer_name"] = (
    df["customer_name"]
      .astype("string")
      .str.strip()
      .str.title()
)
```

Use a function when you have custom logic that would be difficult to express with existing pandas methods. A function can accept more than one parameter:

```python
def add_tax(amount, tax_rate):
    return amount * (1 + tax_rate)

total_with_tax = add_tax(100, 0.2)
print(total_with_tax)
# 120.0
```

The basic pattern is:

```python
def function_name(parameter):
    # Perform one or more steps
    result = parameter
    return result

output = function_name(input_value)
```

Remember the difference between defining and calling a function:

```python
def greet(name):       # Define the function
    return f"Hello, {name}"

message = greet("Alice")  # Call the function
```

The typical workflow is:

1. Get data from a folder or file.
2. Set headers and data types.
3. Add and transform columns.
4. Filter and select columns and rows.
5. Join other tables.
6. Validate and save the result.

---

## 1. Get Data From a Folder or File

### `Folder.Files()` -> `pathlib.Path.glob()` or `rglob()`

Power Query lists files in a folder. Python's standard library can do the same:

```python
# Path objects represent filesystem paths. glob() returns an iterator, so list()
# materializes it when we want to inspect or reuse all matching paths.
folder = Path("data")
files = list(folder.glob("*.csv"))

for file_path in files:
    print(file_path.name)
```

Use `rglob()` to include files in subfolders:

```python
files = list(Path("data").rglob("*.csv"))
```

Read every CSV and combine the results, similar to combining files in Power Query:

```python
# The list comprehension runs once per file and creates one DataFrame per file.
# assign() adds the file name without changing the source DataFrame in place.
files = Path("data").glob("*.csv")

frames = [
    pd.read_csv(file_path).assign(source_file=file_path.name)
    for file_path in files
]

combined = pd.concat(frames, ignore_index=True)
```

`ignore_index=True` creates a new sequential index after appending the files. In production code, consider what should happen if the folder is empty or if one file has different columns.

### `Csv.Document()` -> `pd.read_csv()`

```python
df = pd.read_csv("data/sales.csv")
```

Common options:

```python
df = pd.read_csv(
    "data/sales.csv",
    sep=",",
    encoding="utf-8",
    na_values=["", "N/A", "NULL"],
    dtype={"customer_id": "string"}
)
```

Useful variations:

```python
pd.read_csv("data/file.csv", skiprows=2)       # skip report rows
pd.read_csv("data/file.csv", header=None)      # do not use a row as headers
pd.read_csv("data/file.csv", usecols=["id", "amount"])
```

### `Excel.Workbook()` -> `pd.read_excel()` and `pd.ExcelFile()`

Read one sheet:

```python
df = pd.read_excel("data/report.xlsx", sheet_name="Data")
```

Read all sheets into a dictionary of DataFrames:

```python
sheets = pd.read_excel("data/report.xlsx", sheet_name=None)
sales_df = sheets["Sales"]
```

Inspect sheet names before choosing one:

```python
with pd.ExcelFile("data/report.xlsx") as workbook:
    print(workbook.sheet_names)
```

---

## 2. Set Headers and Data Types

### `Table.Skip()` -> `skiprows`

Skip a known number of rows while reading a file:

```python
df = pd.read_excel(
    "data/report.xlsx",
    skiprows=4
)
```

You can skip specific row numbers with a list:

```python
df = pd.read_excel("data/report.xlsx", skiprows=[0, 1, 3])
```

### Dynamically skip different numbers of junk rows

When files contain different amounts of report titles or blank rows, do not hard-code one `skiprows` value for every file. Read the sheet without assuming a header, find a row containing a known header label, and then read the file again using that row:

```python
# Start with one file. Read every row as data so pandas does not guess the header position.
# header=None preserves the junk rows so we can locate the real header ourselves.
file_path = Path("data/report.xlsx")
raw_df = pd.read_excel(file_path, header=None)

# Check every cell for a known header label and identify its row number.
matching_rows = raw_df.apply(
    # apply() runs this function once per column; any(axis=1) then combines the
    # per-cell results into one True/False value for each row.
    lambda column: column.astype("string").str.strip().eq("Start")
).any(axis=1)

if not matching_rows.any():
    raise ValueError(f"Could not find the header row in {file_path}")

header_row = matching_rows.idxmax()

# Reload the same file, skipping its junk rows and using the discovered row as the header.
# After skiprows, the first remaining row is row 0 from pandas' new perspective.
df = pd.read_excel(
    file_path,
    skiprows=header_row,
    header=0
)
```

In this example, `header=None` is important during the first read: it preserves every worksheet row so the header can be found even when its position changes. `idxmax()` returns the first matching row index. The second read uses `header=0` because the first row remaining after `skiprows` is the real header row.

Repeat these same steps for each file before combining them. Each file gets its own `header_row`, so the files do not need to contain the same number of junk rows. Once each DataFrame has been cleaned and has the same columns and data types, combine them with:

```python
combined = pd.concat([cleaned_df_1, cleaned_df_2], ignore_index=True)
```

If the header is identified by a value in a particular column, you can use a narrower check. For example, if the report label is always in column `0`:

```python
raw_df = pd.read_excel("data/report.xlsx", header=None)
matching_rows = (
    raw_df[0]
      .astype("string")
      .str.contains("Start", na=False, regex=False)
)
header_row = matching_rows.idxmax()
df = pd.read_excel("data/report.xlsx", skiprows=header_row, header=0)
```

The all-cell search is useful when you do not know which raw column contains the label. If the label is always in a particular raw column, the narrower check may be easier to understand while you are learning.

### `Table.PromoteHeaders()` -> `header=0` or assign columns manually

If the first row of the remaining data contains the headers, pandas uses it by default. Make that intent explicit:

```python
df = pd.read_excel(
    "data/report.xlsx",
    skiprows=4,
    header=0
)
```

`header=1` means the second remaining row, not the first row. This is a common off-by-one error when translating from Power Query.

If the data is already loaded without headers:

```python
# iloc[1:] selects every row by position except the first. reset_index() then
# gives the remaining rows a fresh 0, 1, 2... index.
df = pd.read_excel("data/report.xlsx", header=None)
df.columns = df.iloc[0]
df = df.iloc[1:].reset_index(drop=True)
```

### `Table.TransformColumnTypes()` -> `astype()` and `pd.to_datetime()`

#### Python and pandas data types

There are two related ideas to keep separate:

- **Python types** describe individual values, such as one string or one integer.
- **pandas dtypes** describe how an entire Series (DataFrame column) is stored and processed.

Power Query assigns a data type to each column. Pandas also works column by column, but it uses NumPy and pandas dtypes underneath. The common equivalents are:

| Python value type | pandas column dtype | Power Query equivalent | Typical use |
|---|---|---|---|
| `str` | `string` | `type text` | Names, codes, descriptions |
| `int` | `Int64` | `Int64.Type` | Whole numbers that may be missing |
| `float` | `float64` | `type number` | Decimal values |
| `bool` | `boolean` | `type logical` | True/False flags, including missing values |
| `datetime.date` | `object` or `date`-like values | `type date` | Dates without a time |
| `datetime.datetime` | `datetime64[ns]` | `type datetime` | Dates with times |
| `datetime.time` | `object` | `type time` | Times without a date |
| `timedelta` | `timedelta64[ns]` | `type duration` | Elapsed time |
| `bytes` | `object` | No direct common equivalent | Binary data |
| `None` or `pd.NA` | Nullable pandas dtype | `null` value | Missing data |
| Mixed Python values | `object` | Usually a mixed or untyped column | Values needing inspection and cleaning |

`object` is a fallback dtype, not a promise that the column contains text. It means pandas is storing general Python objects, which may be strings, numbers, dates, or mixed values. For a text column, convert it to pandas' nullable `string` dtype. For numeric and date columns, convert them to the specific dtype the data requires.

Python also has `list`, `tuple`, `dict`, and `set` types. These can be useful for individual Python values, but they are not typical tabular column types and do not have direct Power Query column-type equivalents. A column containing them will generally have dtype `object`; normalize or expand those values before exporting tabular data.

Check the type of one Python value with `type()`:

```python
value = 42
print(type(value))
# <class 'int'>
```

Check a pandas Series (a DataFrame column) with `.dtype`:

```python
print(df["amount"].dtype)
```

Check every column with `.dtypes`:

```python
print(df.dtypes)
```

For a more readable overview, `info()` shows each column, its non-missing count, and its dtype:

```python
df.info()
```

Use pandas' type-checking functions when a validation should work across compatible dtype variations:

```python
assert pd.api.types.is_string_dtype(df["customer_name"])
assert pd.api.types.is_numeric_dtype(df["amount"])
assert pd.api.types.is_integer_dtype(df["quantity"])
assert pd.api.types.is_bool_dtype(df["is_active"])
assert pd.api.types.is_datetime64_any_dtype(df["order_date"])
```

These checks inspect the Series' dtype rather than checking whether one particular cell happens to contain a value of the expected Python type. To inspect individual values in a mixed column, use `map(type)`:

```python
print(df["mixed_column"].map(type).value_counts())
```

The result shows how many values have each Python type, which can help explain why pandas assigned the column an `object` dtype.

Convert one column:

```python
df["customer_id"] = df["customer_id"].astype("string")
df["amount"] = df["amount"].astype("float64")
df["quantity"] = df["quantity"].astype("Int64")
```

`Int64` is pandas' nullable integer type and can hold missing values. Regular NumPy `int64` cannot hold `NaN`.

Convert several columns:

```python
# astype() returns a converted DataFrame; the dictionary maps column names to
# pandas dtypes, similar to setting several column types in one PQ step.
df = df.astype({
    "customer_id": "string",
    "quantity": "Int64",
    "amount": "float64"
})
```

Use `DataFrame.rename()` with a dictionary mapping the existing column names to their new names:

Parse dates and times:

```python
# errors="coerce" converts values that cannot be parsed to NaT instead of
# stopping the whole transformation with an exception.
df["order_date"] = pd.to_datetime(
    df["order_date"],
    errors="coerce"
)
```

`errors="coerce"` changes invalid values to `NaT`, which lets you find or filter them:

```python
invalid_dates = df.loc[df["order_date"].isna(), "order_date"]
```

For a known format, specify it when possible:

```python
df["order_date"] = pd.to_datetime(
    df["order_date"],
    format="%d/%m/%Y",
    errors="coerce"
)
```

Check the result rather than assuming the conversion worked:

```python
print(df.dtypes)
```

---

## 3. Add and Transform Columns

### `Table.AddColumn()` -> assignment or `assign()`

Create a column from existing columns:

```python
df["total"] = df["quantity"] * df["unit_price"]
```

Pandas usually infers the data type of a new column from the expression used to create it. When the output needs a predictable type, convert the new column explicitly after creating it:

```python
# The calculation may produce a floating-point column. astype() makes the
# intended output type explicit, similar to setting a type in Power Query.
df["total"] = (
    df["quantity"] * df["unit_price"]
).astype("float64")

# Use pandas' nullable Int64 type when the new integer column may contain
# missing values. Regular int64 cannot represent missing values.
df["year"] = df["order_date"].dt.year.astype("Int64")

# Convert a new text column to pandas' nullable string type.
df["customer_name_clean"] = df["customer_name"].str.strip().astype("string")
```

You can also apply the conversion inside `assign()` when creating several columns:

```python
df = df.assign(
    total=lambda table: (
        table["quantity"] * table["unit_price"]
    ).astype("float64"),
    year=lambda table: table["order_date"].dt.year.astype("Int64")
)
```

Check the entire DataFrame's data types with `dtypes`, or inspect one column with `dtype`:

```python
print(df.dtypes)
print(df["total"].dtype)
```

For a programmatic check, compare the column's dtype with a pandas type-checking function:

```python
assert pd.api.types.is_float_dtype(df["total"])
assert pd.api.types.is_integer_dtype(df["year"])
assert pd.api.types.is_string_dtype(df["customer_name_clean"])
```

This confirms the type that pandas actually applied rather than relying on the type you intended to apply.

Use `assign()` when building a readable chain or several derived columns:

```python
# A lambda receives the current DataFrame as table. This lets each new column
# refer to columns already present in that assign() call.
df = df.assign(
    total=lambda table: table["quantity"] * table["unit_price"],
    year=lambda table: table["order_date"].dt.year
)
```

For row-by-row logic, use `np.select()` or vectorized conditions when possible. Use `apply()` when the logic cannot be expressed clearly with vectorized operations:

```python
import numpy as np

# np.select() evaluates conditions in order. The first true condition wins;
# default supplies the value when none of the conditions is true.
df["size_band"] = np.select(
    [df["amount"] < 100, df["amount"] < 500],
    ["small", "medium"],
    default="large"
)
```

Avoid starting with `apply(axis=1)` for calculations that can be written as column operations. Vectorized expressions are usually clearer and faster.

### `Table.TransformColumns()` -> Series methods, `map()`, `replace()`, and `apply()`

Clean text in one column:

```python
df["customer_name"] = (
    df["customer_name"]
      .astype("string")
      .str.strip()
      .str.title()
)
```

Useful string methods:

```python
df["code"].str.lower()
df["description"].str.contains("refund", na=False, regex=False)
df["description"].str.replace("old", "new", regex=False)
df["description"].str.split(" - ", n=1).str[1]
df["description"].str.partition(" - ")[2]
```

### Reorder names separated by a comma

To change names from `lastname, firstname` to `firstname lastname`, split each value at the first comma and combine the two pieces in the opposite order:

```python
name_parts = df["name"].astype("string").str.split(",", n=1)

# [0] is the text before the comma (last name); [1] is the text after it
# (first name). Strip each piece before joining them with a space.
df["name"] = (
    name_parts.str[1].str.strip()
    + " "
    + name_parts.str[0].str.strip()
)
```

For example, `"Smith, Alice"` becomes `"Alice Smith"`. `n=1` ensures that only the first comma is used as the separator, and the `string` dtype preserves missing values. The same transformation can be written as one expression:

```python
df["name"] = (
    df["name"]
      .astype("string")
      .str.split(",", n=1)
      .str[::-1]
      .str.join(" ")
      .str.strip()
)
```

Here, `.str[::-1]` reverses the two-item lists, and `.str.join(" ")` joins the reversed pieces with a space. The step-by-step version is often easier to debug because each part can be inspected separately.

### Text extraction -> `.str.split()`, `.str.partition()`, and `.str.extract()`

Pandas provides vectorized string operations that are similar to Power Query's delimiter functions. Use `.str` methods when transforming an entire DataFrame column.

#### `Text.BeforeDelimiter()`

Return the text before the first occurrence of a delimiter:

```python
# split() returns a Series of lists. The second .str accessor applies indexing
# to each list, so [0] means the first piece from every row.
df["category"] = (
        df["description"]
            .astype("string")
            .str.split(" - ", n=1)
            .str[0]
)
```

For example, `"Hardware - Keyboard"` becomes `"Hardware"`. The `n=1` argument limits the operation to the first delimiter, which is the usual `Text.BeforeDelimiter()` behavior.

#### `Text.AfterDelimiter()`

Return the text after the first occurrence of a delimiter:

```python
# split() returns a Series of lists. The second .str accessor applies indexing
# to each list, so [1] means the second piece from every row.
df["item"] = (
        df["description"]
            .astype("string")
            .str.split(" - ", n=1)
            .str[1]
)
```

For example, `"Hardware - Keyboard"` becomes `"Keyboard"`.

`.str.partition()` is another clear option because it always returns three parts: the text before the delimiter, the delimiter itself, and the text after the delimiter. The `[2]` selects the final part:

```python
df["item"] = (
        df["description"]
            .astype("string")
            .str.partition(" - ")[2]
)
```

#### `Text.BetweenDelimiters()`

Use `.str.extract()` with a regular expression to return text between two delimiters:

```python
# The regex matches the delimiters outside the capture group; extract() returns
# only the captured text between them.
df["order_id"] = (
        df["description"]
            .astype("string")
            .str.extract(r"\[(.*?)\]", expand=False)
)
```

For example, `"Order [A123] - Keyboard"` becomes `"A123"`. The parentheses in the regular expression define the part to return, while `.*?` matches the shortest possible text between `[` and `]`.

For simple, fixed delimiters, `.str.split()` can also be used:

```python
df["order_id"] = (
        df["description"]
            .str.split("[", n=1)
            .str[1]
            .str.split("]", n=1)
            .str[0]
)
```

Use `.str.extract()` when the delimiters or pattern are more complex. Use `.str.split()` when you want a straightforward literal-delimiter operation.

#### Missing delimiters and missing values

The pandas string dtype preserves missing values. If a delimiter is not present, `.str.split(...).str[1]` and `.str.partition(...)[2]` typically produce a missing value or an empty string depending on the operation and input. If you want missing values to be explicit before later operations such as `ffill()`, convert empty strings to `pd.NA`:

```python
df["item"] = (
        df["description"]
            .astype("string")
            .str.partition(" - ")[2]
            .replace("", pd.NA)
)
```

For a single Python string rather than a DataFrame column, use `partition()` directly:

```python
description = "Hardware - Keyboard"
before, delimiter, after = description.partition(" - ")
```

Use `map()` for a lookup dictionary:

```python
region_names = {"NE": "North East", "SE": "South East"}
df["region_name"] = df["region_code"].map(region_names)
```

Use `apply()` for a custom function that operates on each value:

```python
def clean_postcode(value):
    return str(value).replace(" ", "").upper()

df["postcode"] = df["postcode"].apply(clean_postcode)
```

Be careful with `str(value)`: missing values may become the literal text `"nan"`. For nullable text columns, prefer pandas string methods or handle missing values explicitly.

### Fill down and fill up

Power Query's Fill Down is pandas' forward fill:

```python
df["employee_name"] = df["employee_name"].ffill()
```

If blank strings should also be filled, convert them to missing values first:

```python
df["employee_name"] = (
    df["employee_name"]
      .astype("string")
      .replace("", pd.NA)
      .ffill()
)
```

Fill up with `bfill()`:

```python
df["category"] = df["category"].bfill()
```

### `Table.ReplaceValue()` -> `replace()`, `mask()`, and string methods

Replace exact values:

```python
df["status"] = df["status"].replace({
    "Y": "Yes",
    "N": "No"
})
```

Replace values across the whole DataFrame:

```python
df = df.replace("Unknown", pd.NA)
```

Replace values based on a condition:

```python
df["amount"] = df["amount"].mask(df["amount"] < 0, pd.NA)
```

Replace text patterns:

```python
df["phone"] = (
    df["phone"]
      .astype("string")
      .str.replace(r"[^0-9]", "", regex=True)
)
```

---

## 4. Filter and Select Columns and Rows

### `Table.SelectRows()` -> Boolean filtering or `query()`

Filter with a Boolean condition:

```python
# A Boolean mask is one True/False value per row. loc uses that mask to keep
# matching rows, while copy() creates an independent DataFrame for later edits.
df = df.loc[df["status"] == "Active"].copy()
```

#### Why use `.copy()` after filtering?

The filter creates a DataFrame containing only the matching rows. Adding `.copy()` tells pandas that this filtered result is now an independent table that you plan to transform. This is similar to treating a filtered Power Query result as the input to a new named step.

Without `.copy()`, pandas may return a view that is still connected to the original DataFrame, or a separate copy. That ambiguity can produce a `SettingWithCopyWarning` when you later add or change a column, because pandas cannot be certain which table you intended to modify:

```python
# The filtered result may be a view rather than an independent DataFrame.
active_rows = df.loc[df["status"] == "Active"]
active_rows["reviewed"] = True
```

Use `.copy()` when the filtered result will become a new working table:

```python
# active_rows is independent, so later transformations apply only to it.
active_rows = df.loc[df["status"] == "Active"].copy()
active_rows["reviewed"] = True
```

If you only need to inspect the filtered rows and will not modify them, `.copy()` is usually unnecessary:

```python
active_rows = df.loc[df["status"] == "Active"]
print(active_rows.head())
```

The practical rule is: use `.copy()` when a filtered or selected DataFrame becomes a new table that you will add to or transform. It makes your intent explicit and prevents confusing chained-assignment warnings.

Filter text:

```python
# Use & and | for element-by-element Boolean logic across a Series. Each
# comparison needs parentheses because Python's operator precedence differs
# from the way a Power Query filter expression is written.
df = df.loc[
    df["description"]
      .astype("string")
      .str.contains("refund", na=False, regex=False)
].copy()
```

Combine conditions with `&` for AND and `|` for OR. Put each condition in parentheses:

```python
df = df.loc[
    (df["status"] == "Active")
    & (df["amount"] > 100)
].copy()
```

Filter a range or membership list:

```python
# between() includes both endpoints by default, while isin() tests membership
# in a list of allowed values.
df = df.loc[df["amount"].between(100, 500)].copy()
df = df.loc[df["region"].isin(["NE", "SE"])].copy()
```

Filter missing or non-missing values:

```python
df = df.loc[df["customer_id"].notna()].copy()
df = df.loc[df["customer_id"].isna()].copy()
```

### Filter rows by the type of a column value

When a column contains mixed values, first try to convert each value to the type you expect. Set `errors="coerce"` so values that cannot be converted become a missing value. Then keep only the rows where the converted value is not missing.

#### Keep only rows containing timestamps

```python
start_as_datetime = pd.to_datetime(
    df["Start"],
    errors="coerce"
)

df = df.loc[start_as_datetime.notna()].copy()
```

`pd.to_datetime()` produces a datetime value for valid timestamps and `NaT` (Not a Time) for invalid values. `.notna()` creates the Boolean filter that keeps only the valid timestamp rows.

If you want the column itself to contain datetime values after filtering, assign the converted Series back to the column:

```python
df["Start"] = pd.to_datetime(
    df["Start"],
    errors="coerce"
)

df = df.loc[df["Start"].notna()].copy()
```

#### Keep only rows containing integers

```python
employee_id_as_integer = pd.to_numeric(
    df["Employee ID"],
    errors="coerce"
)

integer_rows = employee_id_as_integer.notna() & employee_id_as_integer.mod(1).eq(0)
df = df.loc[integer_rows].copy()
```

The `notna()` check removes values that are not numeric. The `.mod(1).eq(0)` check removes decimal numbers, leaving whole-number values. If you also want the column converted to pandas' nullable integer type, convert it after filtering:

```python
df["Employee ID"] = pd.to_numeric(
    df["Employee ID"],
    errors="coerce"
).astype("Int64")
```

For a column that should contain numeric values but may legitimately contain decimals, use only `notna()`:

```python
amount_as_number = pd.to_numeric(
    df["amount"],
    errors="coerce"
)

df = df.loc[amount_as_number.notna()].copy()
```

This approach is similar to checking each value with Power Query's `Value.Is()`. It tests whether each value can be interpreted as the desired type; it does not merely inspect the DataFrame's overall dtype. For example, an imported column containing both numbers and text often has dtype `object` or `string`, even when some individual values are valid integers or timestamps.

`query()` can feel closer to a SQL `WHERE` clause:

```python
df = df.query("status == 'Active' and amount > 100").copy()
```

Use Boolean expressions when column names contain spaces or when you want the logic to be completely explicit.

### `Table.RenameColumns()` -> `.rename(columns={...})`

Use `DataFrame.rename()` with a dictionary mapping the existing column names to their new names:

```python
df = df.rename(columns={
    "Employee Name": "employee_name",
    "Employee ID": "employee_id",
    "Paid Time (Hours)": "paid_hours"
})
```

The dictionary key is the current column name and the dictionary value is the replacement name. By default, `rename()` returns a new DataFrame, so assign the result back to `df`.

Rename one column:

```python
df = df.rename(columns={"Start": "start_timestamp"})
```

You can normalize every column name with a string-method chain:

```python
df.columns = (
    df.columns
      .str.strip()
      .str.lower()
      .str.replace(" ", "_", regex=False)
)
```

This is useful when a file contains inconsistent capitalization or extra spaces. Unlike `rename()`, it transforms every column name, so make sure the result does not create duplicate names.

### `Table.SelectColumns()` -> column-list selection

```python
df = df[
    [
        "customer_id",
        "customer_name",
        "order_date",
        "amount"
    ]
]
```

Use `.loc` when selecting rows and columns together:

```python
df = df.loc[
    df["status"] == "Active",
    ["customer_id", "customer_name", "amount"]
]
```

Select columns by type or name pattern:

```python
numeric_columns = df.select_dtypes(include="number").columns
text_columns = df.select_dtypes(include="string").columns
amount_columns = df.filter(regex="amount|total").columns
```

### `Table.ReorderColumns()` -> column-list selection

Assign the columns in the desired order:

```python
column_order = [
    "customer_id",
    "customer_name",
    "order_date",
    "amount"
]
df = df[column_order]
```

Move a few columns to the front while retaining all other columns:

```python
columns_first = ["customer_id", "customer_name"]
remaining = [column for column in df.columns if column not in columns_first]
df = df[columns_first + remaining]
```

### Additional row-cleaning functions

Remove rows with missing values:

```python
df = df.dropna(subset=["customer_id"])
df = df.dropna(how="all")
```

Remove duplicate rows:

```python
df = df.drop_duplicates()
df = df.drop_duplicates(subset=["customer_id"], keep="last")
```

Sort rows:

```python
df = df.sort_values(
    ["customer_id", "order_date"],
    ascending=[True, False]
)
```

Reset the index after filtering or sorting when a clean sequential index is useful:

```python
df = df.reset_index(drop=True)
```

---

## 5. Join With Other Tables

### `Table.NestedJoin()` -> `merge()`

Power Query's nested join and pandas' merge both match rows using key columns:

```python
# many_to_one documents and checks the expected grain: many left rows may match
# one right row. indicator adds a merge-status column for unmatched-key checks.
customers = pd.read_csv("data/customers.csv")

# left_on and right_on are used when the key columns have different names in
# the two DataFrames.
result = orders.merge(
    customers,
    on="customer_id",
    how="left",
    validate="many_to_one",
    indicator=True
)
```

Common join types:

```python
orders.merge(customers, on="customer_id", how="inner")  # matching keys only
orders.merge(customers, on="customer_id", how="left")   # keep every order
orders.merge(customers, on="customer_id", how="right")  # keep every customer
orders.merge(customers, on="customer_id", how="outer")  # keep every key
```

Join using differently named keys:

```python
result = orders.merge(
    customers,
    left_on="customer_id",
    right_on="id",
    how="left"
)
```

`validate` is a valuable data-quality check. For example, `many_to_one` says that many orders may match one customer, but each customer key must be unique in `customers`. The merge raises an error if that assumption is broken.

Use `indicator=True` to see whether each row matched:

```python
unmatched = result.loc[result["_merge"] == "left_only"]
```

If both tables have columns with the same name, add suffixes:

```python
result = left.merge(
    right,
    on="customer_id",
    how="left",
    suffixes=("_order", "_customer")
)
```

### `Table.ExpandTableColumn()` -> select columns after `merge()`

Power Query expands selected fields from a nested table. In pandas, select the right-hand columns before or after the merge:

```python
# A merge produces ordinary columns, not a nested table. Select the right-hand
# fields before merging when you want the pandas equivalent of ExpandTableColumn.
customer_fields = customers[["customer_id", "segment", "region"]]

result = orders.merge(
    customer_fields,
    on="customer_id",
    how="left",
    validate="many_to_one"
)
```

If you already merged all columns:

```python
result = result[
    ["order_id", "customer_id", "amount", "segment", "region"]
]
```

For a one-to-one lookup from a unique key, `map()` can be simpler than `merge()`:

```python
# set_index makes customer_id the lookup key; map then returns the matching
# segment for each order key and leaves unmatched keys as missing values.
segment_by_customer = customers.set_index("customer_id")["segment"]
orders["segment"] = orders["customer_id"].map(segment_by_customer)
```

Use `merge()` when you need multiple columns or want join validation. Use `map()` for a single lookup column.

---

## 6. Validate and Save the Output

Before writing a result, check assumptions:

```python
# assert raises an error immediately when a required data-quality assumption is
# false, instead of allowing a bad result to be saved silently.
assert not df.empty
assert df["customer_id"].notna().all()
assert pd.api.types.is_datetime64_any_dtype(df["order_date"])
```

Useful profiling checks:

```python
print(df.shape)
print(df.isna().sum())
print(df.nunique())
print(df.describe(include="all"))
```

### Save to CSV

```python
# index=False keeps pandas' row index out of the file. The index is useful while
# working in pandas, but it is not normally a business-data column.
df.to_csv("output/clean_orders.csv", index=False)
```

`index=False` prevents the pandas index from becoming an extra column in the output.

### Save to Excel

```python
df.to_excel("output/clean_orders.xlsx", index=False, sheet_name="Clean Data")
```

### Save several DataFrames to one workbook

```python
# ExcelWriter keeps the workbook open while each DataFrame writes to its own
# worksheet. The with block closes and saves the workbook when it ends.
with pd.ExcelWriter("output/report.xlsx") as writer:
    df.to_excel(writer, index=False, sheet_name="Clean Data")
    rejected_rows.to_excel(writer, index=False, sheet_name="Rejected Rows")
```

Create the output folder first if it may not exist:

```python
Path("output").mkdir(parents=True, exist_ok=True)
```

---

## 7. A Complete Cleaning Pattern

This example puts the concepts together without hiding the intermediate steps:

```python
from pathlib import Path
import pandas as pd

input_path = Path("data/orders.csv")
output_path = Path("output/clean_orders.csv")

# Get data from a file
df = pd.read_csv(input_path)

# Inspect the input before changing it
print(df.shape)
print(df.columns.tolist())

# Normalize column names
df.columns = (
    df.columns
      .str.strip()
      .str.lower()
      .str.replace(" ", "_", regex=False)
)

# Set data types
df["order_date"] = pd.to_datetime(
    df["order_date"],
    errors="coerce"
)
df["amount"] = pd.to_numeric(
    df["amount"],
    errors="coerce"
)

# Transform columns
df["customer_name"] = (
    df["customer_name"]
      .astype("string")
      .str.strip()
)

# Filter invalid rows
df = df.loc[
    df["order_date"].notna()
    & df["customer_id"].notna()
].copy()

# Remove duplicates
df = df.drop_duplicates(subset=["order_id"])

# Select and reorder the final columns
final_columns = [
    "order_id",
    "customer_id",
    "customer_name",
    "order_date",
    "amount"
]
df = df[final_columns]

# Validate the output
assert df["order_id"].notna().all()
assert pd.api.types.is_datetime64_any_dtype(df["order_date"])

# Save the result
output_path.parent.mkdir(parents=True, exist_ok=True)
df.to_csv(output_path, index=False)
```

---

## Practice Advice

When learning a new operation, first write the intended result in plain English. Then inspect the relevant Series or DataFrame, write the smallest expression that could work, and check:

```python
print(df.shape)
print(df.dtypes)
print(df.head())
```

Try to predict the output before running the cell. When something fails, read the exception and inspect the object involved. This habit builds the Python intuition that Power Query's step preview normally gives you automatically.
