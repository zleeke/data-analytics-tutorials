# How `org_hierarchy.sql` Works

This walks through each piece of the recursive CTE in [org_hierarchy.sql](./org_hierarchy.sql), so you can follow along with the query used in this video and understand exactly why it's built the way it is.

## The Problem

`main.employees` stores each employee with a `leader_id` pointing to their direct leader — nothing else. That's enough to answer "who does this person report to?" but not "which director, manager, and supervisor does this front-line employee roll up to?" Answering that requires walking up (or down) the leader chain multiple times, which a normal `SELECT` can't do on its own. A recursive CTE can, because it's allowed to reference itself.

## Is a Recursive CTE Like a While Loop?

Yes — if you've written code before, a recursive CTE maps almost directly onto a `while` loop, and that's the fastest way to build intuition for it.

In a typical `while` loop, you:
1. Set up a starting value before the loop begins.
2. Repeat a block of code that transforms the current value into the next value.
3. Keep looping until some condition is no longer true, then stop.
4. Often accumulate results into a list along the way.

A recursive CTE does the exact same thing, just with SQL keywords standing in for loop syntax:

| While loop concept | Recursive CTE equivalent |
|---|---|
| Initial value before the loop | **Anchor member** — the first query, which runs once and seeds the starting rows |
| Loop body that produces the next value from the current one | **Recursive member** — the query that joins back to the CTE's own name, turning "this pass's rows" into "next pass's rows" |
| Loop condition (`while some_condition:`) | The `where` clause in the recursive member (e.g. `where o.level < 4`) — once it's no longer true for a row, that row stops producing new rows |
| Appending each iteration's result to a running list | `union all` — every pass's output gets added to the CTE's overall result set |
| Loop exits naturally when there's nothing left to process | The recursion stops automatically once a pass produces zero new rows, even without an explicit condition |

So when you see `with recursive org_cte as (...)`, you can read it the same way you'd read:

```python
results = list(starting_rows)  # anchor member
current = starting_rows
while current:                  # keeps going until no new rows
    current = next_step(current)  # recursive member joins back to itself
    results += current
# final SELECT then filters/shapes the accumulated results
```

The big difference: a `while` loop processes one value at a time, but a recursive CTE processes an entire *set of rows* per pass — so in this video's query, pass 2 finds every manager at once, pass 3 finds every supervisor at once, and so on, rather than looping employee by employee.

## Stepping Through a Minimal Example

Before tackling the org chart, it helps to see the recursion mechanics on the simplest possible query — one that just counts from 1 to 10:

```sql
with recursive
recursive_cte as (
    select
        1 as n

    union all

    select
        1 + n
    from
        recursive_cte
    where
        n < 10
)
select * from recursive_cte;
```

Here's what happens pass by pass. Each pass only ever looks at the row(s) the *previous* pass produced — never the full result set — and checks the `where n < 10` condition against them:

| Pass | Row(s) available from the previous pass | This pass's row (`1 + n`, if `n < 10`) | Result set so far |
|---|---|---|---|
| 1 (anchor) | — | `n = 1` | `1` |
| 2 | `n = 1` | `1 < 10` ✅ → `1 + 1 = 2` | `1, 2` |
| 3 | `n = 2` | `2 < 10` ✅ → `2 + 1 = 3` | `1, 2, 3` |
| 4 | `n = 3` | `3 < 10` ✅ → `3 + 1 = 4` | `1, 2, 3, 4` |
| ... | ... | ... | ... |
| 10 | `n = 9` | `9 < 10` ✅ → `9 + 1 = 10` | `1, 2, 3, ..., 10` |
| 11 | `n = 10` | `10 < 10` ❌ → **no row produced** | `1, 2, 3, ..., 10` (unchanged) |

Pass 11 produces zero rows, so the recursion stops there. The final `select * from recursive_cte` returns everything accumulated across all passes: the numbers 1 through 10.

Two things to notice, because they carry directly into the org chart query later:
- The condition (`n < 10`) is checked against the *row being extended*, not against some overall counter — this is exactly how `where o.level < 4` works in the org chart query, deciding row by row whether to keep expanding.
- The recursion naturally stops when a pass produces no new rows. You don't have to tell it "stop after 10 passes" — the `where` clause simply stops matching, and that ends the loop.

## The Two Parts of a Recursive CTE

Every recursive CTE has exactly two parts, joined by `union all`:

1. **Anchor member** — a plain, non-recursive query that produces the *starting rows*. It runs once.
2. **Recursive member** — a query that joins back to the CTE's own name (`org_cte`). It keeps running, feeding its own output back in as input, until it produces zero new rows.

```sql
with recursive
org_cte as (
    -- anchor member (runs once)
    select ...
    from main.employees
    where leader_id is null

    union all

    -- recursive member (runs repeatedly)
    select ...
    from main.employees e
    join org_cte o on e.leader_id = o.employee_id
    where o.level < 4
      and not list_contains(o.path, e.employee_id)
)
select ... from org_cte where level = 4;
```

Tying this back to the while-loop analogy: pass 1 runs the anchor (the loop's starting value), pass 2 joins the recursive member against the anchor's output (the first loop iteration), pass 3 joins it against pass 2's output (the next iteration), and so on — until a pass produces no rows or the stop condition (`where o.level < 4`) prevents further expansion, just like a `while` loop's condition becoming false.

## Anchor Member — Finding the Roots (Directors)

```sql
select
    employee_id,
    employee_name,
    hire_date,
    department,
    1 as level,
    [employee_id] as path,
    employee_id as director_id,
    employee_name as director_name,
    cast(null as varchar) as manager_id,
    cast(null as varchar) as manager_name,
    cast(null as varchar) as supervisor_id,
    cast(null as varchar) as supervisor_name
from main.employees
where leader_id is null
```

- `where leader_id is null` finds the top of the org chart — employees with no leader above them. These are the directors, and they seed the recursion.
- `1 as level` marks these as level 1. Level tracks how many steps down the chain we've traveled: 1 = director, 2 = manager, 3 = supervisor, 4 = front-line employee.
- `[employee_id] as path` starts a list containing just this employee's ID. `path` is a running list of every employee ID visited so far in this branch of the recursion — it exists purely to detect cycles later (more on this below).
- `employee_id as director_id` / `employee_name as director_name` — since this row *is* the director, it seeds its own ID/name into the "director" columns. These columns are carried forward unchanged through every later recursive step, which is how the director's identity survives all the way down to the front-line employee's row.
- The `manager_*` and `supervisor_*` columns start out `null` because a director has no manager or supervisor above them. They'll get filled in on later recursive passes. The `cast(null as varchar)` matters — DuckDB needs both the anchor and recursive member to agree on data types column-by-column, so a bare `null` (typed as an unknown/integer default) would clash with the `varchar` employee IDs produced later, which is exactly the "Cannot mix INTEGER and VARCHAR" error you hit earlier.

## Recursive Member — Walking Down One Level at a Time

```sql
select
    e.employee_id,
    e.employee_name,
    e.hire_date,
    e.department,
    o.level + 1,
    o.path || [e.employee_id],
    o.director_id,
    o.director_name,
    case when o.level = 1 then e.employee_id else o.manager_id end,
    case when o.level = 1 then e.employee_name else o.manager_name end,
    case when o.level = 2 then e.employee_id else o.supervisor_id end,
    case when o.level = 2 then e.employee_name else o.supervisor_name end
from main.employees e
join org_cte o
    on e.leader_id = o.employee_id
where o.level < 4
    and not list_contains(o.path, e.employee_id)
```

- `join org_cte o on e.leader_id = o.employee_id` is the core move: `o` is the set of rows produced by the *previous* pass, and this join finds every employee `e` whose `leader_id` points at one of those already-found people. On pass 2, `o` holds the directors, so this finds their direct reports (managers). On pass 3, `o` holds the managers, so this finds their direct reports (supervisors). And so on.
- `o.level + 1` increments the level for each new row, so managers land on level 2, supervisors on level 3, front-line employees on level 4.
- `o.path || [e.employee_id]` appends the new employee's ID onto the running path list.
- `o.director_id`, `o.director_name` are passed through unchanged — once a row has a director, it keeps that same director on every subsequent pass, no matter how many levels deep it goes.
- The `manager_*` and `supervisor_*` columns use a `case` to decide, on each pass, whether *this step* is the one that should "lock in" that value:
  - `case when o.level = 1 then e.employee_id else o.manager_id end` — if the row we're extending (`o`) was a director (level 1), then the new employee (`e`) being added *is* the manager, so capture their ID/name. Otherwise, just carry forward whatever manager was already recorded.
  - Same logic for supervisor, but triggered when `o.level = 2` (extending a manager row means the new employee is the supervisor).
  - By level 4 (front-line employee), all three — director, manager, supervisor — have already been locked in on earlier passes and are just passed through untouched.
- `where o.level < 4` is the **stop condition**. Once a row reaches level 4 (front-line employee), it's excluded from being extended further, so the recursion doesn't try to keep walking past the bottom of the hierarchy.
- `and not list_contains(o.path, e.employee_id)` is a **cycle guard**. If the data ever had a loop (e.g., A reports to B, B reports to A), this stops the recursion from re-adding an employee who's already in the current chain, which would otherwise cause it to run forever. Checking exact list membership (rather than something like a substring match on a concatenated string) avoids false positives where one ID happens to be a substring of another.

## Final `select` — Flattening to One Row Per Front-Line Employee

```sql
select
    employee_id,
    employee_name,
    hire_date,
    department,
    supervisor_id,
    supervisor_name,
    manager_id,
    manager_name,
    director_id,
    director_name
from org_cte
where level = 4
order by director_name, manager_name, supervisor_name, employee_name;
```

- By the time a row reaches `level = 4`, it represents a front-line employee, and it's already carrying the fully resolved `director_id/name`, `manager_id/name`, and `supervisor_id/name` columns from the recursive steps above.
- `where level = 4` filters out every intermediate row (directors, managers, supervisors) produced along the way, leaving one row per front-line employee with their entire leadership chain flattened into adjacent columns.
- The `order by` just makes the output easy to scan by org branch when demoing.

## Key Takeaway

A recursive CTE doesn't "look up the whole chain" in one step — it takes one hop per pass (director → manager → supervisor → employee), the same way a `while` loop takes one step per iteration. The trick to flattening a hierarchy is to **carry state forward** (the `director_id`, `manager_id`, `supervisor_id` columns) across those passes, filling in each one only at the exact pass where it becomes known, then filtering to the level you actually care about at the end.

## Caveat Worth Mentioning

This query assumes every branch of the org chart is exactly four levels deep (director → manager → supervisor → employee). If some employees report directly to a manager or director (a shorter chain), the fixed `level = 4` filter would exclude them. A more robust version would instead filter to "leaf" employees — rows with no one reporting to them — regardless of what level they land on.
