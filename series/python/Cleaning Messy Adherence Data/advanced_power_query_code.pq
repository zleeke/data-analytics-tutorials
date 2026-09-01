let
    /*
    ============================================================
    WHAT SplitEntry IS DOING
    ============================================================

    This function takes ONE actual-state entry (an activity name
    plus a start/end time) and figures out which scheduled block(s)
    it belongs to. If the entry fits entirely inside one block, it
    hands back one row. If it SPANS two or more scheduleRecords (e.g. an
    entry that starts during "Phones" but runs past 10:00 into
    "Break"), it chops the entry into multiple pieces -- one row
    per block it touches -- each trimmed to fit inside that block.

    It does this by calling itself again (see the "@SplitEntry"
    calls below) each time it needs to move on to the NEXT
    scheduled block, checking a new block on each call, until the
    entry has been fully accounted for. This is called RECURSION --
    Power Query doesn't have a "keep going until done" loop for
    this kind of variable-length task, so a self-calling function
    is the way to do it in M.

    Every call returns a RECORD with two things in it:
      Rows      = the list of cleaned/split rows produced so far
      NextIndex = which block index we ended up on -- handed back
                  to the caller so the NEXT actual entry knows
                  where to resume its own search (see splitFold)

    ---- Walking through the pieces ----

    scheduleRecords                = the full list of this employee's scheduled scheduleRecords
    blockIndex                     = which block we're currently checking (0 = first)
    block                          = the actual scheduled block at that position
    scheduleRecordstart / blockEnd = that block's boundaries
    isLastBlock                    = true if there's no block after this one to possibly carry overflow into

    makeRow(startTime, endTime):
      Builds one output row. Notice it clips BOTH ends before
      writing them into the row:
        actual_start_time = List.Max({startTime, scheduleRecordstart})
          -> if the entry started earlier than this block begins,
             pull the start UP to scheduleRecordstart (never show a time
             before the block actually started)
        actual_end_time = List.Min({endTime, blockEnd})
          -> if the entry runs later than this block ends, pull
             the end DOWN to blockEnd (never show a time after
             the block actually ended)
      This clipping happens on every row this function produces,
      which is what stops "actual before scheduled_start_time" or
      "actual after scheduled_end_time" from ever showing up in
      the output.

    ---- The four possible outcomes (the "result" if/else chain) ----

    1) if not isLastBlock and startT >= blockEnd:
       "We haven't even reached the right block yet."
       This entry starts at or after the block we're looking at
       ends, so this block is irrelevant -- skip it and try the
       NEXT block instead, without writing any row yet.
       -> @SplitEntry(..., blockIndex + 1, ...)

    2) else if isLastBlock:
       "This is the last block there is -- nowhere else to send
       overflow." Write one row, clipped to fit, and stop. Any
       time past blockEnd is simply dropped (there's no later
       block to carry it into).
       -> [Rows = {makeRow(startT, endT)}, NextIndex = blockIndex]

    3) else if endT <= blockEnd:
       "Good news -- this entry fits entirely inside the current
       block." Write one row and stop; no splitting needed.
       -> [Rows = {makeRow(startT, endT)}, NextIndex = blockIndex]

    4) else (the entry crosses the boundary into the NEXT block):
       "This entry starts in this block but runs past its end."
       Split it into two pieces:
         row1 = the part that belongs to THIS block, clipped at
                blockEnd (makeRow(startT, blockEnd))
         rest = call SplitEntry again for the LEFTOVER part,
                starting exactly at blockEnd and running to the
                original endT, checking it against the NEXT block
                (blockIndex + 1)
       Whatever rows "rest" comes back with (it might split again,
       and again, if the entry spans 3+ scheduleRecords) get appended after
       row1, and NextIndex bubbles back up from however deep the
       recursion went.
       -> [Rows = {row1} & rest[Rows], NextIndex = rest[NextIndex]]

    Example: an entry runs 09:58-10:17, and it needs to cross from
    Phones (ends 10:00) into Break (10:00-10:15) into Tasks
    (starts 10:15):
      Call 1 (blockIndex=0, Phones):    outcome 4 -> emits
        [09:58-10:00, Phones], recurses with (10:00, 10:17)
      Call 2 (blockIndex=1, Break):     outcome 4 -> emits
        [10:00-10:15, Break], recurses with (10:15, 10:17)
      Call 3 (blockIndex=2, Tasks):     outcome 3 (or 2, if Tasks
        is the last block) -> emits [10:15-10:17, Tasks], stops
      Final Rows = all three pieces, stitched together in order.
    ============================================================
    */

    // Local function: recursively split/clip one actual-state entry
    // against the employee's scheduled scheduleRecords
    SplitEntry = (scheduleRecords as list, blockIndex as number, actualActivity as text, startT as datetime, endT as datetime, employeeId as any, employeeName as any) as record =>
        let
            block = scheduleRecords{blockIndex},
            scheduleRecordstart = block[scheduled_start_time],
            blockEnd = block[scheduled_end_time],
            isLastBlock = blockIndex = List.Count(scheduleRecords) - 1,

            // Always clip the start up to this block's start, and the
            // end down to this block's end, so a row can never show
            // an actual time outside the scheduled block it's tagged to
            makeRow = (startTime as datetime, endTime as datetime) as record => [
                employee_id = employeeId,
                employee_name = employeeName,
                scheduled_activity = block[scheduled_activity],
                scheduled_start_time = block[scheduled_start_time],
                scheduled_end_time = block[scheduled_end_time],
                actual_activity = actualActivity,
                actual_start_time = List.Max({startTime, scheduleRecordstart}),
                actual_end_time = List.Min({endTime, blockEnd})
            ],

            result =
                // Case 1: not there yet -- move on to the next block
                if not isLastBlock and startT >= blockEnd then
                    @SplitEntry(scheduleRecords, blockIndex + 1, actualActivity, startT, endT, employeeId, employeeName)

                // Case 2: last block available -- clip and stop, drop any overflow
                else if isLastBlock then
                    [Rows = {makeRow(startT, endT)}, NextIndex = blockIndex]

                // Case 3: entry fits entirely inside this block -- one row, done
                else if endT <= blockEnd then
                    [Rows = {makeRow(startT, endT)}, NextIndex = blockIndex]

                // Case 4: entry crosses into the next block -- split it in two
                //         (or more, via recursion) and stitch the pieces together
                else
                    let
                        row1 = makeRow(startT, blockEnd),
                        rest = @SplitEntry(scheduleRecords, blockIndex + 1, actualActivity, blockEnd, endT, employeeId, employeeName)
                    in
                        [Rows = {row1} & rest[Rows], NextIndex = rest[NextIndex]]
        in
            result,

    // ---- Local function: clean one employee's sub-table ----
    CleanEmployee = (empTable as table) as table =>
        let
            // Get the employee ID and name from the first row of the sub-table
            // Keep in that empTable contains all raw data for each individual employee
            // This allows us to handle each employee separately
            employeeId = empTable{0}[employee_id],
            employeeName = empTable{0}[employee_name],

            // This creates a sorted table of unique scheduled scheduleRecords for the employee
            scheduledTable = Table.Sort(
                Table.Distinct(Table.SelectColumns(empTable, {"scheduled_activity", "scheduled_start_time", "scheduled_end_time"})),
                {{"scheduled_start_time", Order.Ascending}}
            ),
            
            // Convert the scheduled table to a list of records for easier processing
            scheduleRecords = Table.ToRecords(scheduledTable),

            // Determine the start of the first scheduled scheduleRecord and the end of the last scheduled scheduleRecord for the entire time period in view
            shiftStart = scheduleRecords{0}[scheduled_start_time],
            shiftEnd = scheduleRecords{List.Count(scheduleRecords) - 1}[scheduled_end_time],

            // NEW: pull real actual rows, then drop anything that falls
            // entirely outside [shiftStart, shiftEnd] (no overlap at all),
            // and clip the surviving rows' timestamps up/down to the shift
            // boundaries BEFORE any gap-filling or splitting happens.
            actualTableRaw = Table.SelectRows(empTable, each [actual_activity] <> null),

            actualTableInRange = Table.SelectRows(actualTableRaw, each [actual_end_time] > shiftStart and [actual_start_time] < shiftEnd),

            actualTableClippedStart = Table.TransformColumns(actualTableInRange, {{"actual_start_time", each List.Max({_, shiftStart}), type datetime}}),

            actualTableClipped = Table.TransformColumns(actualTableClippedStart, {{"actual_end_time", each List.Min({_, shiftEnd}), type datetime}}),

            actualTable = Table.Sort(
                Table.SelectColumns(actualTableClipped, {"actual_activity", "actual_start_time", "actual_end_time"}),
                {{"actual_start_time", Order.Ascending}}
            ),
            actualRows = Table.ToRecords(actualTable),

            /*
            ============================================================
            EXAMPLE: How List.Accumulate builds the gap-filled timeline
            ============================================================

            Think of List.Accumulate as a loop that walks through each
            actual row IN ORDER, carrying two things forward as it goes:
            - Rows:   the growing list of output rows built so far
            - Cursor: "the last time we have accounted for"

            Say shiftStart = 08:00, and actualRows contains:
            Row 1: Available   08:05 - 08:30
            Row 2: Talking     08:30 - 09:00
            Row 3: Available   09:20 - 09:45   <-- gap before this one!

            STARTING STATE (before the loop runs):
            state = [ Rows = {}, Cursor = 08:00 ]

            --- Processing Row 1 (Available, 08:05-08:30) ---
            Is row[actual_start_time] (08:05) > state[Cursor] (08:00)? YES
                -> there's an 08:00-08:05 gap nobody logged -> build a gapRow:
                { Hard Logout, 08:00, 08:05 }
            newRows = {} & {gapRow} & {Row 1}
                    = { [Hard Logout 08:00-08:05], [Available 08:05-08:30] }
            new state = [ Rows = newRows, Cursor = 08:30 ]   <- Cursor moves
                                                                    to this row's end

            --- Processing Row 2 (Talking, 08:30-09:00) ---
            Is 08:30 > state[Cursor] (08:30)? NO (they're equal, no gap)
                -> gapRow = {} (empty, nothing to add)
            newRows = {Hard Logout, Available} & {} & {Row 2}
                    = { [Hard Logout 08:00-08:05], [Available 08:05-08:30],
                        [Talking 08:30-09:00] }
            new state = [ Rows = newRows, Cursor = 09:00 ]

            --- Processing Row 3 (Available, 09:20-09:45) ---
            Is 09:20 > state[Cursor] (09:00)? YES
                -> there's a 09:00-09:20 gap -> build a gapRow:
                { Hard Logout, 09:00, 09:20 }
            newRows = {...3 rows so far...} & {gapRow} & {Row 3}
                    = { [Hard Logout 08:00-08:05], [Available 08:05-08:30],
                        [Talking 08:30-09:00], [Hard Logout 09:00-09:20],
                        [Available 09:20-09:45] }
            new state = [ Rows = newRows, Cursor = 09:45 ]

            FINAL RESULT after all 3 rows are processed:
            timelineFold[Rows] = 5 rows total (2 of them synthetic Hard
                                Logout rows filling the gaps we found)
            timelineFold[Cursor] = 09:45  <- this becomes useful again
                                later, to check for a TRAILING gap at
                                the very end of the shift

            In short: List.Accumulate re-implements a simple "for each row,
            compare it to what came before, and remember where we left off"
            loop -- something Power Query doesn't have a native for-loop
            for, so List.Accumulate carrying { Rows, Cursor } forward is
            the M equivalent.
            ============================================================
            */

            // Gap-fill between/before actual rows
            timelineFold = List.Accumulate(
                actualRows,
                [Rows = {}, Cursor = shiftStart],
                (state, row) =>
                    let
                        gapRow = if row[actual_start_time] > state[Cursor]
                            then {[actual_activity = "Hard Logout", actual_start_time = state[Cursor], actual_end_time = row[actual_start_time]]}
                            else {},
                        newRows = state[Rows] & gapRow & {row}
                    in
                        [Rows = newRows, Cursor = row[actual_end_time]]
            ),

            // Trailing gap: if recorded activity stops before shiftEnd, fill it
            trailingGapRow = if timelineFold[Cursor] < shiftEnd
                then {[actual_activity = "Hard Logout", actual_start_time = timelineFold[Cursor], actual_end_time = shiftEnd]}
                else {},

            timeline = timelineFold[Rows] & trailingGapRow,

            splitFold = List.Accumulate(
                timeline,
                [Rows = {}, BlockIndex = 0],
                (state, entry) =>
                    let
                        splitResult = SplitEntry(scheduleRecords, state[BlockIndex], entry[actual_activity], entry[actual_start_time], entry[actual_end_time], employeeId, employeeName)
                    in
                        [Rows = state[Rows] & splitResult[Rows], BlockIndex = splitResult[NextIndex]]
            ),

            cleanRecords = splitFold[Rows],

            outputColumns = {"employee_id", "employee_name", "scheduled_activity", "scheduled_start_time", "scheduled_end_time", "actual_activity", "actual_start_time", "actual_end_time"},

            cleanTableRaw = if List.Count(cleanRecords) = 0
                then #table(outputColumns, {})
                else Table.FromRecords(cleanRecords, outputColumns),

            // NEW: safety net -- drop any zero/negative-duration slivers
            // that could still slip through from an edge case
            cleanTable = Table.SelectRows(cleanTableRaw, each [actual_start_time] < [actual_end_time])
        in
            cleanTable,

    // ---- Step 1: Get the raw data from the Excel file and prep it ----
    Source = Excel.Workbook(File.Contents("/Users/zanderleeke/Desktop/Git/data-analytics-tutorials/series/python/Cleaning Messy Adherence Data/messy_schedule_adherence.xlsx"), null, true),
    Navigation = Source{[Item = "Sheet1", Kind = "Sheet"]}[Data],
    PromotedHeaders = Table.PromoteHeaders(Navigation, [PromoteAllScalars = true]),

    TypedColumns = Table.TransformColumnTypes(PromotedHeaders, {
        {"employee_id", type text},
        {"employee_name", type text},
        {"scheduled_activity", type text},
        {"scheduled_start_time", type datetime},
        {"scheduled_end_time", type datetime},
        {"actual_activity", type text},
        {"actual_start_time", type datetime},
        {"actual_end_time", type datetime}
    }),

    // ---- Step 2: group by employee and clean each group ----
    Grouped = Table.Group(TypedColumns, {"employee_id"}, {
        {"CleanedTable", each CleanEmployee(_), type table}
    }),

    Combined = Table.Combine(Grouped[CleanedTable]),

    // ---- Step 3: Add calculated columns and final aggregation ----
    FinalisedTypes = Table.TransformColumnTypes(Combined, {
        {"employee_id", type text},
        {"employee_name", type text},
        {"scheduled_activity", type text},
        {"scheduled_start_time", type datetime},
        {"scheduled_end_time", type datetime},
        {"actual_activity", type text},
        {"actual_start_time", type datetime},
        {"actual_end_time", type datetime}
    }),

    AddedScheduledDate = Table.AddColumn(FinalisedTypes, "scheduled_date", each DateTime.Date([scheduled_start_time]), type date),

    AddedActualActivityHours = Table.AddColumn(AddedScheduledDate, "actual_activity_hours", each Duration.TotalHours([actual_end_time] - [actual_start_time]), type number),

    FinalAggregation = Table.Group(AddedActualActivityHours, {"employee_id", "employee_name", "scheduled_date"}, {
        {"min_scheduled_start", each List.Min([scheduled_start_time]), type datetime},
        {"max_scheduled_end", each List.Max([scheduled_end_time]), type datetime},
        {"min_actual_start", each List.Min([actual_start_time]), type datetime},
        {"max_actual_end", each List.Max([actual_end_time]), type datetime},
        {"total_actual_activity_hours", each List.Sum([actual_activity_hours]), type number}
    })
in
    FinalAggregation