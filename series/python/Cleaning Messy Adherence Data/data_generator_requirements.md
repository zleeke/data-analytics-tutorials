# Synthetic Schedule Adherence Data Generator Requirements

Generate synthetic schedule adherence data for the **"Cleaning Messy Excel Data with Pandas"** video.

## Dataset Structure

Data covers **5 employees**, each working a **5x8 schedule**:

- Monday–Friday
- 8-hour shift 
- Two 15-minute breaks per day
- One 45-minute lunch per day
- Break/lunch order:
  1. Morning break
  2. Lunch
  3. Afternoon break

Each row pairs a **scheduled activity block** with an **actual call-state event** that overlapped it.

### Scheduled Activities

- `Phones`
- `Tasks`
- `Lunch`
- `Break`

Scheduled blocks are always contiguous for a given employee/day:

> One activity's `scheduled_end_time` is the next activity's `scheduled_start_time`.

### Actual Activities

Possible actual call states:

- `Available`
- `Talking`
- `Hold`
- `Wrap-Up`
- `Task Work`
- `Soft Logout`
- `Unplanned Activity`
- Blank — employee is not logged in

Actual activity blocks are also contiguous. One call state's `actual_end_time` is the next call state's `actual_end_time` unless the employee fully logs out of their queue manager system during the day and then logs back in. In that situation, there would be a blank call state to indicate that the employee fully logged out.

The `actual_start_time` for a call state must always occur **before** the `scheduled_end_time` of a scheduled block. For example, the following should never occur in the data. In this example, the employee was scheduled for phones on 7/1/2026 from 8:00 AM - 10:00 AM. They had the customer on hold from 2026-07-06 09:58:29 until 2026-07-06 10:00:36, and then resumed talking to the customer at 2026-07-06 10:00:36. Because the employee resumed talking to the customer at 2026-07-06 10:00:36, which is after the scheduled end of her phone block at 10:00 AM, this actual_activity record should be aligned to their scheduled Break from 10:00 AM - 10:15 AM, rather than the scheduled Phone block.

| employee_id | employee_name   | scheduled_activity | scheduled_start_time | scheduled_end_time  | actual_activity | actual_start_time   | actual_end_time     |
| ----------- | --------------- | ------------------ | -------------------- | ------------------- | --------------- | ------------------- | ------------------- |
| EMP_006     | Connie Lawrence | Phones             | 2026-07-01 08:00:00  | 2026-07-01 10:00:00 | Hold            | 2026-07-06 09:58:29 | 2026-07-06 10:00:36 |
| EMP_006     | Connie Lawrence | Phones             | 2026-07-01 08:00:00  | 2026-07-01 10:00:00 | Talking         | 2026-07-06 10:00:36 | 2026-07-06 10:07:01 |
| EMP_006     | Connie Lawrence | Break              | 2026-07-01 10:00:00  | 2026-07-01 10:15:00 | Break           | 2026-07-06 10:07:01 | 2026-07-06 10:22:01 |

---

## Actual State Machine

Actual call states follow a realistic state machine rather than being randomly selected.

### Phones

Available (Employee is in the phone queue and ready to take a call)
    ↓
Talking (Employee received a call and is talking to the customer)
    ↓
Hold ↔ Talking (Employee places the customer on hold and then returns to caller)
    ↓
Wrap-Up (Employee ends the call with the customer and is automatically placed in the Wrap-Up call state so they can complete their after call work before putting themselves back in Available so they can receive another call)
    ↓
Available

Employees can sometimes enter:

* `Soft Logout`
* `Unplanned Activity`

These deviations are rare. They always occur during an `Available` or `Wrap-Up` call state.

### Tasks

The normal state is:

```text
Task Work
```

Employees can rarely enter:

* `Unplanned Activity`
* `Soft Logout`

while scheduled for tasks.

### Break / Lunch

The employee normally remains in the matching state:

```text
Break → Break
Lunch → Lunch
```

A brief deviation into:

* `Unplanned Activity`
* `Soft Logout`

may occasionally occur, but this is rare.

### State Transition Rules

* No actual state repeats back-to-back.
* Actual activity should follow a realistic state progression rather than random selection.

---

# Deliberately Injected Real-World Scenarios

The following scenarios must be deliberately represented in the generated data.

## 1. Not Logged In at the Start of the Day

The employee logs in late, leaving a blank gap at the beginning of the day.

The blank row has:

* No `actual_activity`
* Blank `actual_start_time`
* Blank `actual_end_time`

Example:

| employee_id | employee_name   | scheduled_activity | scheduled_start_time | scheduled_end_time  | actual_activity | actual_start_time   | actual_end_time     |
| ----------- | --------------- | ------------------ | -------------------- | ------------------- | --------------- | ------------------- | ------------------- |
| EMP_006     | Connie Lawrence | Phones             | 2026-07-01 08:00:00  | 2026-07-01 10:00:00 |                 |                     |                     |
| EMP_006     | Connie Lawrence | Phones             | 2026-07-01 08:00:00  | 2026-07-01 10:00:00 | Soft Logout     | 2026-07-01 08:07:00 | 2026-07-01 08:09:19 |

---

## 2. Not Logged In at the End of the Day

The employee logs out early, leaving a blank gap at the end of the day.

The blank row has:

* No `actual_activity`
* Blank `actual_start_time`
* Blank `actual_end_time`

Example:

| employee_id | employee_name | scheduled_activity | scheduled_start_time | scheduled_end_time  | actual_activity | actual_start_time   | actual_end_time     |
| ----------- | ------------- | ------------------ | -------------------- | ------------------- | --------------- | ------------------- | ------------------- |
| EMP_011     | Marcus Diaz   | Tasks              | 2026-07-01 15:30:00  | 2026-07-01 16:00:00 | Task Work       | 2026-07-01 15:31:12 | 2026-07-01 15:44:47 |
| EMP_011     | Marcus Diaz   | Tasks              | 2026-07-01 15:30:00  | 2026-07-01 16:00:00 |                 |                     |                     |

---

## 3. Mid-Day Logout

The employee logs out and then logs back in before the end of the day.

This creates a blank gap in the middle of the day.

The blank row has:

* No `actual_activity`
* Blank `actual_start_time`
* Blank `actual_end_time`

Example:

| employee_id | employee_name | scheduled_activity | scheduled_start_time | scheduled_end_time  | actual_activity | actual_start_time   | actual_end_time     |
| ----------- | ------------- | ------------------ | -------------------- | ------------------- | --------------- | ------------------- | ------------------- |
| EMP_014     | Priya Nair    | Tasks              | 2026-07-01 12:45:00  | 2026-07-01 15:15:00 | Task Work       | 2026-07-01 12:46:03 | 2026-07-01 13:31:55 |
| EMP_014     | Priya Nair    | Tasks              | 2026-07-01 12:45:00  | 2026-07-01 15:15:00 |                 |                     |                     |
| EMP_014     | Priya Nair    | Tasks              | 2026-07-01 12:45:00  | 2026-07-01 15:15:00 | Soft Logout     | 2026-07-01 13:47:10 | 2026-07-01 13:51:34 |

---

## 4. Early/Late Login

The employee's actual login is **never exactly equal to their scheduled shift start**.

The actual login must always occur either:

* A few minutes early, or
* A few minutes late

Example:

| employee_id | employee_name | scheduled_activity | scheduled_start_time | scheduled_end_time  | actual_activity | actual_start_time   | actual_end_time     |
| ----------- | ------------- | ------------------ | -------------------- | ------------------- | --------------- | ------------------- | ------------------- |
| EMP_002     | Jordan Blake  | Phones             | 2026-07-01 08:00:00  | 2026-07-01 10:00:00 | Soft Logout     | 2026-07-01 07:51:42 | 2026-07-01 07:54:09 |

---

## 5. Late Carryover

An employee stays in a call state past the end of its scheduled block.

Therefore: `actual_end_time` > `scheduled_end_time`

The overflowing call state remains associated with the scheduled block under which it originated. It must **not** be duplicated under the next scheduled block.

The next scheduled block's actual event cannot begin until the employee actually switches into that state. Therefore, its `actual_start_time` may be later than its `scheduled_start_time`.

Example:

| employee_id | employee_name  | scheduled_activity | scheduled_start_time | scheduled_end_time  | actual_activity | actual_start_time   | actual_end_time     |
| ----------- | -------------- | ------------------ | -------------------- | ------------------- | --------------- | ------------------- | ------------------- |
| EMP_009     | Renee Castillo | Phones             | 2026-07-01 10:15:00  | 2026-07-01 12:00:00 | Wrap-Up         | 2026-07-01 11:58:13 | 2026-07-01 12:12:45 |
| EMP_009     | Renee Castillo | Lunch              | 2026-07-01 12:00:00  | 2026-07-01 12:45:00 | Lunch           | 2026-07-01 12:12:45 | 2026-07-01 12:44:50 |

---

# Timeline Drift Rules

Once the actual timeline diverges from the scheduled timeline, it must **remain based on the actual timeline** rather than snapping back to the schedule.

Timeline drift can be introduced by:

* The day's login offset
* A late carryover/overflow
* A logout gap

After drift occurs, subsequent actual activity continues from wherever the actual timeline currently ends.

For example:

Scheduled:
08:00 ───────── 10:00 ───────── 10:15 ───────── 12:00

Actual:
07:54 ───────── 10:04 ───────── 10:04 ───────── 12:12
          ↑                    ↑
       drift begins       timeline continues

The generator must **not artificially realign** actual events with scheduled times.

---

# Actual Timeline Continuity

Under normal conditions:

previous.actual_end_time == next.actual_start_time

Actual activity timestamps must therefore be contiguous across surrounding rows.

The only exception is if the employee logs out from their queue manager system during the middle of their shift, leaving a blank gap during their day.

Blank-gap rows contain no actual activity and no actual timestamps.

Actual start/end times should only equal their scheduled counterparts **by coincidence**. They should not be forced to match.

---

# Summary of Requirements

The generated data should satisfy all of the following:

* 5 employees
* Monday–Friday workweek
* 8-hour shifts
* Two 15-minute breaks per day
* One 45-minute lunch per day
* Scheduled activities are contiguous
* Actual activities follow a realistic state machine
* No actual state repeats consecutively
* Actual activities are normally contiguous
* Actual timelines can drift from scheduled timelines
* Actual timelines never automatically snap back to the schedule
* Login time is always early or late, never exactly on schedule
* Include late-login gaps
* Include early-logout gaps
* Include mid-day logout gaps
* Include late carryover/overflow
* Preserve the originating scheduled block for overflow events
* Allow subsequent scheduled blocks to begin later than their scheduled start times
* Keep blank rows for periods when the employee is not logged in
* Make the resulting data realistic enough to demonstrate cleaning and schedule-adherence analysis with Pandas
