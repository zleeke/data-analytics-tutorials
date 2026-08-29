"""
Generates synthetic schedule adherence data for the "Cleaning Messy Excel Data
with Pandas" video, matching the shape of example_data.xlsx.

Each row pairs a scheduled activity block (Phones, Tasks, Lunch, Break) with an
actual call-state event (Available, Talking, Hold, Wrap-Up, Task Work,
Soft Logout, Unplanned Activity, or blank if not logged in) that overlapped it.
Scheduled blocks are always contiguous for a given employee/day (one activity's
scheduled_end_time is the next activity's scheduled_start_time).

Actual call states follow a realistic state machine instead of random picks:
- Phones: Available -> Talking -> (Hold <-> Talking) -> Wrap-Up -> Available/
  Soft Logout/Unplanned Activity.
- Tasks: Task Work <-> Unplanned Activity/Soft Logout.
- Break/Lunch: the employee sits in the matching "Break"/"Lunch" state.
No state repeats back-to-back.

Three messy real-world scenarios are deliberately injected:
1) Not logged in: the employee logs in late, leaving a blank gap (no
   actual_activity, blank start/end) at the start of the day.
2) Early/late login: the employee's actual login is essentially never exactly
   at their scheduled shift start - always some minutes early or late.
3) Late carryover: an employee stays in a call state past the end of its
   scheduled block, so the same actual event also appears under the next
   scheduled block with an actual_end_time later than that block's own
   scheduled_end_time.

Writes messy_schedule_adherence.xlsx in this same folder.
"""

import random
from datetime import datetime, time, timedelta
from pathlib import Path

import pandas as pd
from faker import Faker

Faker.seed(42)
random.seed(42)
fake = Faker()

OUTPUT_DIR = Path(__file__).parent
TARGET_ROW_COUNT = 5000

NUM_EMPLOYEES = 20
SCHEDULE_YEAR = 2026
SCHEDULE_MONTH = 7  # July 2026
SHIFT_START_HOUR = 8  # 8:00 AM

# Scheduled shift made up of contiguous activity blocks (hours). Each block's
# start is exactly the prior block's end - no scheduling gaps in a day.
BLOCK_TEMPLATE = [
    ("Phones", 3.0),
    ("Break", 0.25),
    ("Tasks", 2.5),
    ("Lunch", 0.5),
    ("Phones", 1.75),
]

# The state an employee lands in when they start a block with no carryover.
FRESH_STATE = {"Phones": "Available", "Tasks": "Task Work", "Break": "Break", "Lunch": "Lunch"}

# Valid next states per activity - never includes the current state, so the
# same actual_activity never appears twice back-to-back.
TRANSITIONS = {
    "Phones": {
        "Soft Logout": ["Available"],
        "Available": ["Talking", "Unplanned Activity", "Soft Logout"],
        "Talking": ["Hold", "Wrap-Up"],
        "Hold": ["Talking"],
        "Wrap-Up": ["Available", "Soft Logout", "Unplanned Activity"],
        "Unplanned Activity": ["Available", "Soft Logout"],
    },
    "Tasks": {
        "Soft Logout": ["Task Work"],
        "Task Work": ["Unplanned Activity", "Soft Logout"],
        "Unplanned Activity": ["Task Work", "Soft Logout"],
    },
}

# Typical minutes spent in each state before transitioning to the next one.
DURATION_RANGES = {
    "Available": (2, 20),
    "Talking": (2, 15),
    "Hold": (1, 5),
    "Wrap-Up": (1, 4),
    "Soft Logout": (1, 8),
    "Unplanned Activity": (2, 12),
    "Task Work": (5, 30),
}

P_OVERFLOW = 0.20  # stayed in a call state past the block's scheduled end

EMPLOYEE_IDS = [f"EMP_{n:03d}" for n in range(1, NUM_EMPLOYEES + 1)]
EMPLOYEE_NAMES = {employee_id: fake.name() for employee_id in EMPLOYEE_IDS}

# --- Build the list of weekdays available to schedule shifts on ---
first_day = datetime(SCHEDULE_YEAR, SCHEDULE_MONTH, 1)
schedule_dates = []
current_day = first_day
while len(schedule_dates) < 60:
    if current_day.weekday() < 5:  # Monday-Friday only
        schedule_dates.append(current_day.date())
    current_day += timedelta(days=1)


def build_blocks(shift_date):
    """Return the day's scheduled activity blocks as contiguous time windows."""
    blocks = []
    cursor = datetime.combine(shift_date, time(SHIFT_START_HOUR, 0))
    for activity, hours in BLOCK_TEMPLATE:
        block_end = cursor + timedelta(hours=hours)
        blocks.append({"activity": activity, "start": cursor, "end": block_end})
        cursor = block_end
    return blocks


def generate_block_events(activity, start_state, window_start, window_end):
    """Build a state-machine-driven chain of actual events filling a window."""
    if window_start >= window_end:
        return []

    if activity in ("Break", "Lunch"):
        return [{"state": FRESH_STATE[activity], "start": window_start, "end": window_end}]

    events = []
    cursor = window_start
    state = start_state
    while cursor < window_end:
        min_minutes, max_minutes = DURATION_RANGES[state]
        duration = timedelta(minutes=random.uniform(min_minutes, max_minutes))
        event_end = min(cursor + duration, window_end)
        events.append({"state": state, "start": cursor, "end": event_end})
        cursor = event_end
        if cursor >= window_end:
            break
        state = random.choice(TRANSITIONS[activity][state])
    return events


def make_row(employee_id, block, state, start, end):
    return {
        "employee_id": employee_id,
        "employee_name": EMPLOYEE_NAMES[employee_id],
        "scheduled_activity": block["activity"],
        "scheduled_start_time": block["start"],
        "scheduled_end_time": block["end"],
        "actual_activity": state,
        "actual_start_time": start,
        "actual_end_time": end,
    }


rows = []
employee_order = list(EMPLOYEE_IDS)
random.shuffle(employee_order)

for employee_id in employee_order:
    if len(rows) >= TARGET_ROW_COUNT:
        break

    for shift_date in schedule_dates:
        if len(rows) >= TARGET_ROW_COUNT:
            break

        blocks = build_blocks(shift_date)
        carry_over_event = None  # actual event spilling over from the prior block

        for i, block in enumerate(blocks):
            activity = block["activity"]
            window_start = block["start"]
            pending_rows = []

            if i == 0:
                # Login is essentially never exactly at the scheduled shift start.
                offset_minutes = 0
                while abs(offset_minutes) < 2:
                    offset_minutes = round(random.gauss(0, 10))

                if offset_minutes > 0:
                    # Logged in late: blank gap, then Soft Logout once they log in.
                    login_time = block["start"] + timedelta(minutes=offset_minutes)
                    pending_rows.append(make_row(employee_id, block, None, None, None))
                    window_start = login_time
                else:
                    # Logged in early, but still shows Soft Logout until available.
                    window_start = block["start"] + timedelta(minutes=offset_minutes)
                start_state = "Soft Logout"
            elif carry_over_event is not None:
                # Attach the overlapping carryover event as its own row here.
                pending_rows.append(
                    make_row(
                        employee_id,
                        block,
                        carry_over_event["state"],
                        carry_over_event["start"],
                        carry_over_event["end"],
                    )
                )
                window_start = max(block["start"], carry_over_event["end"])
                start_state = FRESH_STATE[activity]
                carry_over_event = None
            else:
                start_state = FRESH_STATE[activity]

            events = generate_block_events(activity, start_state, window_start, block["end"])

            # Scenario 3: the block's last event runs past its scheduled end.
            if events and i < len(blocks) - 1 and random.random() < P_OVERFLOW:
                overflow_minutes = random.randint(2, 12)
                events[-1]["end"] = events[-1]["end"] + timedelta(minutes=overflow_minutes)
                carry_over_event = events[-1]

            for event in events:
                pending_rows.append(make_row(employee_id, block, event["state"], event["start"], event["end"]))

            rows.extend(pending_rows)

rows = rows[:TARGET_ROW_COUNT]

adherence_df = pd.DataFrame(rows).sort_values(
    ["employee_id", "scheduled_start_time", "actual_start_time"], na_position="first"
)

adherence_df.to_excel(OUTPUT_DIR / "messy_schedule_adherence.xlsx", index=False)

print(f"Wrote {len(adherence_df)} rows to messy_schedule_adherence.xlsx")
