"""
clean_adherence_data.py

Transforms raw adherence data (scheduled activities + actual call-state
records, on independent/overlapping timelines) into a cleaned dataset where
every actual-state row is sliced to belong to exactly one scheduled activity
block. Built for adherence dashboarding.

Logic:
  1. Drop placeholder rows (blank actual_activity / actual_start_time / actual_end_time).
  2. For each employee, walk the actual timeline in order. Any gap between
     consecutive actual records (including before the very first one) is
     filled with a synthetic "Hard Logout" row.
  3. Walk that gap-filled actual timeline against the employee's scheduled
     blocks (in schedule order). Any actual record that spans a scheduled
     boundary is split into multiple rows -- one per scheduled block it
     overlaps -- each clipped to that block's start/end, keeping the same
     actual_activity label and the true actual timestamps for the clip.
  4. Overflow past the end of the LAST scheduled block of the day is clipped
     to scheduled_end_time with no continuation row (nothing to carry it
     into).

Usage:
    python clean_adherence_data.py raw_data.xlsx clean_data.xlsx [--sheet SHEET_NAME]
"""

import argparse
import sys

import pandas as pd

REQUIRED_COLUMNS = [
    "employee_id",
    "employee_name",
    "scheduled_activity",
    "scheduled_start_time",
    "scheduled_end_time",
    "actual_activity",
    "actual_start_time",
    "actual_end_time",
]

HARD_LOGOUT_LABEL = "Hard Logout"


def load_raw_data(path: str, sheet_name=0) -> pd.DataFrame:
    df = pd.read_excel(path, sheet_name=sheet_name, dtype=str)

    missing = [c for c in REQUIRED_COLUMNS if c not in df.columns]
    if missing:
        raise ValueError(f"Input file is missing required columns: {missing}")

    df = df[REQUIRED_COLUMNS].copy()

    for col in ["scheduled_start_time", "scheduled_end_time",
                "actual_start_time", "actual_end_time"]:
        df[col] = pd.to_datetime(df[col], errors="coerce")

    # Blank strings in text-ish actual fields should read as NaN/NaT, not "nan"
    df["actual_activity"] = df["actual_activity"].replace(
        {"": None, "nan": None, "NaT": None}
    )

    return df


def get_scheduled_blocks(emp_df: pd.DataFrame) -> list[dict]:
    """Distinct scheduled blocks for one employee, in schedule order."""
    blocks = (
        emp_df[["scheduled_activity", "scheduled_start_time", "scheduled_end_time"]]
        .drop_duplicates()
        .sort_values("scheduled_start_time")
        .to_dict("records")
    )
    return blocks


def get_actual_timeline(emp_df: pd.DataFrame) -> list[dict]:
    """Real (non-placeholder) actual rows for one employee, in time order."""
    actual = emp_df.dropna(
        subset=["actual_activity", "actual_start_time", "actual_end_time"]
    ).sort_values("actual_start_time")

    return [
        {
            "actual_activity": r["actual_activity"],
            "actual_start_time": r["actual_start_time"],
            "actual_end_time": r["actual_end_time"],
        }
        for _, r in actual.iterrows()
    ]


def fill_gaps_with_hard_logout(actual_rows: list[dict], shift_start) -> list[dict]:
    """Insert synthetic Hard Logout rows into any gap in the actual timeline,
    including the gap before the first real actual record."""
    timeline = []
    cursor = shift_start

    for row in actual_rows:
        if row["actual_start_time"] > cursor:
            timeline.append({
                "actual_activity": HARD_LOGOUT_LABEL,
                "actual_start_time": cursor,
                "actual_end_time": row["actual_start_time"],
            })
        timeline.append(row)
        cursor = row["actual_end_time"]

    return timeline


def split_against_scheduled_blocks(timeline: list[dict], blocks: list[dict],
                                    employee_id, employee_name) -> list[dict]:
    """Walk the actual timeline against the scheduled blocks, splitting /
    clipping any actual row that crosses a scheduled boundary."""
    clean_rows = []
    block_index = 0

    for entry in timeline:
        remaining_start = entry["actual_start_time"]
        remaining_end = entry["actual_end_time"]

        while remaining_start < remaining_end:
            # Advance to the block that actually contains remaining_start
            while (block_index < len(blocks) - 1
                   and remaining_start >= blocks[block_index]["scheduled_end_time"]):
                block_index += 1

            current_block = blocks[block_index]
            is_last_block = block_index == len(blocks) - 1

            if is_last_block:
                # Nothing left to split into -- clip and stop (drop overflow).
                piece_end = min(remaining_end, current_block["scheduled_end_time"])
                clean_rows.append(_row(
                    employee_id, employee_name, current_block,
                    entry["actual_activity"], remaining_start, piece_end,
                ))
                remaining_start = remaining_end

            elif remaining_end <= current_block["scheduled_end_time"]:
                # Fits entirely inside the current block.
                clean_rows.append(_row(
                    employee_id, employee_name, current_block,
                    entry["actual_activity"], remaining_start, remaining_end,
                ))
                remaining_start = remaining_end

            else:
                # Crosses the boundary -- clip this piece, carry the rest forward.
                piece_end = current_block["scheduled_end_time"]
                clean_rows.append(_row(
                    employee_id, employee_name, current_block,
                    entry["actual_activity"], remaining_start, piece_end,
                ))
                remaining_start = piece_end
                # loop continues; block_index advances above on next pass

    return clean_rows


def _row(employee_id, employee_name, block, actual_activity, start, end) -> dict:
    return {
        "employee_id": employee_id,
        "employee_name": employee_name,
        "scheduled_activity": block["scheduled_activity"],
        "scheduled_start_time": block["scheduled_start_time"],
        "scheduled_end_time": block["scheduled_end_time"],
        "actual_activity": actual_activity,
        "actual_start_time": start,
        "actual_end_time": end,
    }


def clean_adherence_data(raw_df: pd.DataFrame) -> pd.DataFrame:
    all_clean_rows = []

    # Preserve employee order of first appearance
    employee_ids = raw_df["employee_id"].drop_duplicates().tolist()

    for employee_id in employee_ids:
        emp_df = raw_df[raw_df["employee_id"] == employee_id]
        employee_name = emp_df["employee_name"].iloc[0]

        blocks = get_scheduled_blocks(emp_df)
        if not blocks:
            continue

        actual_rows = get_actual_timeline(emp_df)
        timeline = fill_gaps_with_hard_logout(actual_rows, blocks[0]["scheduled_start_time"])
        clean_rows = split_against_scheduled_blocks(timeline, blocks, employee_id, employee_name)

        all_clean_rows.extend(clean_rows)

    clean_df = pd.DataFrame(all_clean_rows, columns=REQUIRED_COLUMNS)
    return clean_df


def main():
    parser = argparse.ArgumentParser(description="Clean raw adherence data for dashboarding.")
    parser.add_argument("input_path", help="Path to raw_data.xlsx")
    parser.add_argument("output_path", help="Path to write clean_data.xlsx")
    parser.add_argument("--sheet", default=0, help="Sheet name or index in the input file (default: first sheet)")
    args = parser.parse_args()

    raw_df = load_raw_data(args.input_path, sheet_name=args.sheet)
    clean_df = clean_adherence_data(raw_df)

    with pd.ExcelWriter(args.output_path, engine="openpyxl") as writer:
        clean_df.to_excel(writer, index=False, sheet_name="clean_data")

    print(f"Wrote {len(clean_df)} cleaned rows to {args.output_path}")


if __name__ == "__main__":
    sys.exit(main())