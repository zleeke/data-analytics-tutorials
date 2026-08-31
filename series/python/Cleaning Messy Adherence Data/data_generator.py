import itertools
import random
from datetime import datetime, time, timedelta
from pathlib import Path

import pandas as pd
from faker import Faker

Faker.seed(42)
random.seed(42)
fake = Faker()

OUTPUT_DIR = Path(__file__).parent

NUM_EMPLOYEES = 5
NUM_SHIFT_DAYS = 5  # one Monday-Friday work week
SCHEDULE_YEAR = 2026
SCHEDULE_MONTH = 7  # July 2026
SHIFT_START_HOUR = 8  # 8:00 AM

# Scheduled shift made up of contiguous activity blocks (hours). Each block's
# start is exactly the prior block's end - no scheduling gaps in a day.
# Break in the first half of the day, then lunch, then a second break in the
# afternoon: two 15-minute breaks (0.25h) and one 45-minute lunch (0.75h).
BLOCK_TEMPLATE = [
    ("Phones", 2.0),
    ("Break", 0.25),
    ("Phones", 1.75),
    ("Lunch", 0.75),
    ("Tasks", 2.5),
    ("Break", 0.25),
    ("Tasks", 0.5),
]

# The state an employee lands in when they start a block with no carryover,
# and the state Break/Lunch/Tasks fall back into after a rare deviation ends.
FRESH_STATE = {
    "Phones": "Available"
    , "Tasks": "Task Work"
    , "Break": "Break"
    , "Lunch": "Lunch"
    }

# Soft Logout/Unplanned Activity are rare deviations from any activity's
# primary flow, not part of the expected normal cycle.
RARE_STATES = ("Soft Logout", "Unplanned Activity")
RARE_DEVIATION_PROB = 0.10

# Which primary states can trigger a rare deviation, per activity.
RARE_ENTRY_ELIGIBLE = {
    "Phones": {"Available", "Wrap-Up"},
    "Tasks": {"Task Work"},
    "Break": {"Break"},
    "Lunch": {"Lunch"},
}

# The normal Phones cycle: Available -> Talking -> (Hold <-> Talking) -> Wrap-Up -> Available.
# Weighted so most calls go straight to Wrap-Up, with holds being less common.
PHONE_NEXT = {
    "Available": [("Talking", 1.0)],
    "Talking": [("Hold", 0.25), ("Wrap-Up", 0.75)],
    "Hold": [("Talking", 1.0)],
    "Wrap-Up": [("Available", 1.0)],
}

# Typical minutes spent in a state before transitioning - only used for the
# Phones cycle states and the rare Soft Logout/Unplanned Activity deviations.
# Tasks/Break/Lunch fill the rest of their window in one event by default.
DURATION_RANGES = {
    "Available": (2, 20),
    "Talking": (2, 15),
    "Hold": (1, 5),
    "Wrap-Up": (1, 4),
    "Soft Logout": (1, 8),
    "Unplanned Activity": (2, 12),
}

P_OVERFLOW = 0.20  # stayed in a call state past the block's scheduled end
P_MIDDAY_LOGOUT = 0.12  # logged out and back in during a Tasks block
P_END_OF_DAY_LOGOUT = 0.15  # logged out early, before the scheduled shift end

EMPLOYEE_IDS = [f"EMP_{n:03d}" for n in range(1, NUM_EMPLOYEES + 1)]
EMPLOYEE_NAMES = {employee_id: fake.name() for employee_id in EMPLOYEE_IDS}

# --- Build one Monday-Friday work week to schedule shifts on ---
first_day = datetime(SCHEDULE_YEAR, SCHEDULE_MONTH, 1)
schedule_dates = []
current_day = first_day
while current_day.weekday() != 0:  # advance to the first Monday
    current_day += timedelta(days=1)
while len(schedule_dates) < NUM_SHIFT_DAYS:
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
    """Build a state-machine-driven chain of actual events filling a window.

    Tasks/Break/Lunch stay in their primary state for the whole window by
    default (one event); Phones cycles Available/Talking/Hold/Wrap-Up. Any
    activity can rarely deviate into Soft Logout/Unplanned Activity before
    returning to its primary state. No state repeats back-to-back.
    """
    if window_start >= window_end:
        return []

    events = []
    cursor = window_start
    state = start_state
    while cursor < window_end:
        is_rare = state in RARE_STATES
        # Tasks/Break/Lunch primary states fill the rest of the window by default.
        if activity != "Phones" and not is_rare:
            event_end = window_end
        else:
            min_minutes, max_minutes = DURATION_RANGES[state]
            remaining_minutes = (window_end - cursor).total_seconds() / 60
            duration = min(random.uniform(min_minutes, max_minutes), remaining_minutes)
            event_end = cursor + timedelta(minutes=duration)

        events.append({"state": state, "start": cursor, "end": event_end})
        cursor = event_end
        if cursor >= window_end:
            break

        if is_rare:
            state = FRESH_STATE[activity]
        elif state in RARE_ENTRY_ELIGIBLE.get(activity, ()) and random.random() < RARE_DEVIATION_PROB:
            state = random.choice(RARE_STATES)
        elif activity == "Phones":
            options, weights = zip(*PHONE_NEXT[state])
            state = random.choices(options, weights=weights)[0]
        else:
            state = FRESH_STATE[activity]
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
        "_seq": next(row_sequence),
    }


row_sequence = itertools.count()
rows = []

for employee_id in EMPLOYEE_IDS:
    for shift_date in schedule_dates:
        blocks = build_blocks(shift_date)
        actual_cursor = None  # where the employee's actual timeline currently sits

        for i, block in enumerate(blocks):
            activity = block["activity"]
            block_duration = block["end"] - block["start"]
            pending_rows = []
            is_last_block = i == len(blocks) - 1

            if i == 0:
                # Login is essentially never exactly at the scheduled shift start.
                offset_minutes = 0
                while abs(offset_minutes) < 2:
                    offset_minutes = random.gauss(0, 10)

                if offset_minutes > 0:
                    # Logged in late: blank gap, then Soft Logout once they log in.
                    login_time = block["start"] + timedelta(minutes=offset_minutes)
                    pending_rows.append(make_row(employee_id, block, None, None, None))
                    window_start = login_time
                else:
                    # Logged in early, but still shows Soft Logout until available.
                    window_start = block["start"] + timedelta(minutes=offset_minutes)
                start_state = "Soft Logout"
            else:
                # Contiguous continuation from wherever the actual timeline left off -
                # never snaps back to the schedule, so any drift persists forward.
                start_state = FRESH_STATE[activity]
                window_start = actual_cursor

            # The block covers exactly its scheduled duration, wherever it starts.
            window_end = window_start + block_duration
            events = generate_block_events(activity, start_state, window_start, window_end)
            next_cursor = None

            # Scenario 3: mid-day logout, only for a middle Phones/Tasks block
            # with enough events to split into a before/after gap.
            if (
                activity in ("Phones", "Tasks")
                and 0 < i < len(blocks) - 1
                and len(events) >= 2
                and random.random() < P_MIDDAY_LOGOUT
            ):
                split_index = random.randint(1, len(events) - 1)
                kept_events = events[:split_index]
                gap_start = kept_events[-1]["end"]
                gap_end = min(window_end, gap_start + timedelta(minutes=random.uniform(5, 25)))
                pending_rows.extend(make_row(employee_id, block, e["state"], e["start"], e["end"]) for e in kept_events)
                pending_rows.append(make_row(employee_id, block, None, None, None))
                events = generate_block_events(activity, "Soft Logout", gap_end, window_end)
                next_cursor = gap_end  # fallback if no events resume before the block ends

            if events:
                if not is_last_block and random.random() < P_OVERFLOW:
                    # Scenario 5: the block's last event runs past its scheduled end,
                    # but it stays associated with this block only.
                    overflow_minutes = random.uniform(2, 12)
                    events[-1]["end"] = events[-1]["end"] + timedelta(minutes=overflow_minutes)
                    next_cursor = events[-1]["end"]
                elif is_last_block and random.random() < P_END_OF_DAY_LOGOUT:
                    # Scenario 2: logged out early, leaving a blank gap through end of day.
                    early_logout_minutes = random.uniform(8, 40)
                    earliest_end = events[-1]["start"] + timedelta(minutes=1)
                    events[-1]["end"] = max(earliest_end, events[-1]["end"] - timedelta(minutes=early_logout_minutes))
                    for event in events:
                        pending_rows.append(make_row(employee_id, block, event["state"], event["start"], event["end"]))
                    pending_rows.append(make_row(employee_id, block, None, None, None))
                    events = []
                else:
                    next_cursor = events[-1]["end"]

            for event in events:
                pending_rows.append(make_row(employee_id, block, event["state"], event["start"], event["end"]))

            actual_cursor = next_cursor
            rows.extend(pending_rows)

adherence_df = pd.DataFrame(rows).sort_values(["employee_id", "_seq"]).drop(columns="_seq")

adherence_df.to_excel(OUTPUT_DIR / "messy_schedule_adherence.xlsx", index=False)

print(f"Wrote {len(adherence_df)} rows to messy_schedule_adherence.xlsx")
