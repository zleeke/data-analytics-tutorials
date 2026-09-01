# Understanding `splitFold`

`splitFold` is the step in `CleanEmployee` that takes the gap-filled `timeline` (a list of "actual" activity rows, including synthetic "Hard Logout" rows) and matches each one up against the employee's scheduled blocks — splitting any entry that spans more than one scheduled block into multiple rows.

```powerquery
splitFold = List.Accumulate(
    timeline,
    [Rows = {}, BlockIndex = 0],
    (state, entry) =>
        let
            splitResult = SplitEntry(
                scheduleRows,
                state[BlockIndex],
                entry[actual_activity],
                entry[actual_start_time],
                entry[actual_end_time],
                employeeId,
                employeeName
            )
        in
            [
                Rows = state[Rows] & splitResult[Rows],
                BlockIndex = splitResult[NextIndex]
            ]
),
```

## The three ingredients

| Name | What it is |
|---|---|
| `timeline` | The list being looped over — one record per actual/gap row, in chronological order |
| `state` | The accumulator — carries `Rows` (all output rows built so far) and `BlockIndex` (which scheduled block to resume checking from) forward between iterations |
| `entry` | The single `timeline` record currently being processed on this iteration |

`List.Accumulate` is Power Query's version of a `for` loop that carries a running value (`state`) from one iteration to the next. Here it's essentially:

```
for each entry in timeline:
    result = SplitEntry(scheduleRows, state.BlockIndex, entry...)
    state.Rows = state.Rows & result.Rows   // & concatenates the two lists, it does not add numbers
    state.BlockIndex = result.NextIndex
```

## Why `BlockIndex` carries forward

`scheduleRows` is sorted chronologically, and `timeline` is also sorted chronologically. That means once an entry has been matched to (say) block 2, the *next* entry can never belong to an earlier block — so there's no need to re-check block 0 and block 1 again. Carrying `BlockIndex` forward lets each entry resume scanning exactly where the previous one left off, instead of starting from block 0 every time.

## `SplitEntry`'s job

For a single `entry`, `SplitEntry(scheduleRows, blockIndex, activity, startT, endT, employeeId, employeeName)` decides one of four things:

1. **Not there yet** — `entry` starts at or after the current block ends → skip this block, try `blockIndex + 1`
2. **Last block** — no more blocks to check → clip the entry to this block and stop (drop any overflow)
3. **Fits entirely** — `entry` ends before/at the current block's end → clip and stop, one row produced
4. **Spans the boundary** — `entry` runs past the current block's end → emit one row for the part inside this block, then recurse into the next block for the leftover part

Case 4 is why `SplitEntry` can turn **one** `timeline` entry into **multiple** output rows.

---

## Worked example

Say an employee's `scheduleRows` are:

| scheduled_activity | start | end |
|---|---|---|
| Phones | 09:00 | 10:00 |
| Break | 10:00 | 10:15 |
| Tasks | 10:15 | 11:00 |

And `timeline` contains just one entry, logged as "Phones" but actually running well past the scheduled end of the Phones block:

```
entry = [actual_activity = "Phones", actual_start_time = 09:58, actual_end_time = 10:17]
```

`splitFold` starts with `state = [Rows = {}, BlockIndex = 0]`, so `SplitEntry` is first called against block 0 (Phones). Because `entry` runs past 10:00, `SplitEntry` recurses forward one block at a time until the whole 09:58–10:17 span is accounted for:

| Recursive call | Block checked | Does entry fit? | Row emitted | Leftover passed to next call |
|---|---|---|---|---|
| 1 | Phones (09:00–10:00) | No — runs past 10:00 | Phones, 09:58–10:00 | 10:00–10:17 |
| 2 | Break (10:00–10:15) | No — runs past 10:15 | Break, 10:00–10:15 | 10:15–10:17 |
| 3 | Tasks (10:15–11:00) | Yes — fits entirely | Tasks, 10:15–10:17 | *(none — done)* |

Each row is clipped to its own block's boundaries, so the three rows produced are:

```
row1 = [scheduled_activity = "Phones", actual_start_time = 09:58, actual_end_time = 10:00]
row2 = [scheduled_activity = "Break",  actual_start_time = 10:00, actual_end_time = 10:15]
row3 = [scheduled_activity = "Tasks",  actual_start_time = 10:15, actual_end_time = 10:17]
```

`SplitEntry` returns these three rows plus `NextIndex = 2` (the Tasks block, where call 3 stopped):

```
splitResult = [Rows = {row1, row2, row3}, NextIndex = 2]
```

Back in `splitFold`, that result is folded into `state`:

```
state = [Rows = {row1, row2, row3}, BlockIndex = 2]
```

One messy `timeline` entry became **three clean rows**, each tagged to the correct scheduled block. Because `BlockIndex` is now `2`, the *next* `timeline` entry resumes scanning at the Tasks block instead of re-checking Phones or Break.

---

## Second example: an entry that fits cleanly (no split needed)

If the next `timeline` entry is:

```
[actual_activity = "Tasks", actual_start_time = 10:17, actual_end_time = 10:45]
```

`SplitEntry` is called with `blockIndex = 2` (Tasks, 10:15–11:00):

- `entry` runs 10:17 → 10:45, which fits entirely inside this block → **Case 3**
- Emits one row: Tasks, 10:17–10:45
- Returns `NextIndex = 2` (unchanged, since we're still in the Tasks block)

No recursion needed — one entry, one row.

---

## Why this matters

- Every activity is guaranteed to be reported against the scheduled block it actually happened during, even if the raw "actual" log doesn't line up neatly with schedule boundaries.
- An entry that overlaps two or three schedule blocks (e.g. someone logged "Phones" for a stretch that bleeds into their break) gets split into separate rows per block, each clipped so `actual_start_time`/`actual_end_time` never fall outside the scheduled block they're tagged to.
- `BlockIndex` carrying forward across `List.Accumulate` iterations keeps this efficient — each entry resumes scanning from where the previous entry left off rather than restarting from the first schedule block every time.
