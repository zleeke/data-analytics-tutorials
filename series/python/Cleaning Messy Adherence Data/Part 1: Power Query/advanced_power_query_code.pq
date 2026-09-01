let
    /*
    ============================================================
    WHAT SplitEntry IS DOING
    ============================================================

    This function takes ONE actual-state entry (an activity name
    plus a start/end time) and figures out which scheduled block(s)
    it belongs to. If the entry fits entirely inside one block, it
    hands back one row. If it SPANS two or more scheduleRows (e.g. an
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

    scheduleRows     = the full list of this employee's scheduled scheduleRows
    blockIndex = which block we're currently checking (0 = first)
    block      = the actual scheduled block at that position
    scheduleRowstart / blockEnd = that block's boundaries
    isLastBlock = true if there's no block after this one to
                  possibly carry overflow into

    makeRow(startTime, endTime):
      Builds one output row. Notice it clips BOTH ends before
      writing them into the row:
        actual_start_time = List.Max({startTime, scheduleRowstart})
          -> if the entry started earlier than this block begins,
             pull the start UP to scheduleRowstart (never show a time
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
       and again, if the entry spans 3+ scheduleRows) get appended after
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
    // against the employee's scheduled scheduleRows
    SplitEntry = (
        // This is a list of records. Each record contains a block of the employee's schedule, like:
        // [
        //   scheduled_activity = "Phones",
        //   scheduled_start_time = #datetime(2024, 6, 1, 9, 0, 0),
        //   scheduled_end_time = #datetime(2024, 6, 1, 10, 0, 0)
        // ]
        scheduleRows as list, 
        // The index of the current block within scheduleRows.
        blockIndex as number, 
        // This is the actual_activity from the row of timeline data that we are trying to place into the schedule
        actualActivity as text, 
        // This is the actual_start_time from the row of timeline data that we are trying to place into the schedule
        startT as datetime,
        // This is the actual_end_time from the row of timeline data that we are trying to place into the schedule
        endT as datetime,
        // This is the employee_id and employee_name for the employee who's data is being processed
        // This will not change regardless of which schedule block we are currently processing
        employeeId as any, 
        employeeName as any
    ) as record =>

        let
            // Grab the current schedule block and its start/end times
            scheduleBlock = scheduleRows{blockIndex},
            blockStartTime = scheduleBlock[scheduled_start_time],
            blockEndTime = scheduleBlock[scheduled_end_time],
            // Check if this is the last block in the schedule
            isLastBlock = blockIndex = List.Count(scheduleRows) - 1,

            // Always clip the start up to this block's start, and the
            // end down to this block's end, so a row can never show
            // an actual time outside the scheduled block it's tagged to
            makeRow = (startTime as datetime, endTime as datetime) as record => [
                employee_id = employeeId,
                employee_name = employeeName,
                scheduled_activity = scheduleBlock[scheduled_activity],
                scheduled_start_time = scheduleBlock[scheduled_start_time],
                scheduled_end_time = scheduleBlock[scheduled_end_time],
                actual_activity = actualActivity,
                actual_start_time = List.Max({startTime, blockStartTime}),
                actual_end_time = List.Min({endTime, blockEndTime})
            ],

            result =
                // Case 1: not there yet -- move on to the next block
                if not isLastBlock and startT >= blockEndTime then
                    @SplitEntry(scheduleRows, blockIndex + 1, actualActivity, startT, endT, employeeId, employeeName)

                // Case 2: last block available -- clip and stop, drop any overflow
                else if isLastBlock then
                    [Rows = {makeRow(startT, endT)}, NextIndex = blockIndex]

                // Case 3: entry fits entirely inside this block -- one row, done
                else if endT <= blockEndTime then
                    [Rows = {makeRow(startT, endT)}, NextIndex = blockIndex]

                // Case 4: entry crosses into the next block -- split it in two
                //         (or more, via recursion) and stitch the pieces together
                else
                    let
                        row1 = makeRow(startT, blockEndTime),
                        rest = @SplitEntry(scheduleRows, blockIndex + 1, actualActivity, blockEndTime, endT, employeeId, employeeName)
                    in
                        [Rows = {row1} & rest[Rows], NextIndex = rest[NextIndex]]
        in
            result,

    // ---- Local function: clean one employee's sub-table ----
    CleanEmployee = (empTable as table) as table =>
        let
            // Get the employee ID and name from the first row of the sub-table
            // Keep in mind that empTable contains all raw data for each individual employee
            // This allows us to handle each employee separately
            employeeId = empTable{0}[employee_id],
            employeeName = empTable{0}[employee_name],

            // This creates a sorted table of unique scheduled rows for the employee
            scheduledTable = 
                Table.Sort(
                    Table.Distinct(
                        Table.SelectColumns(
                            empTable, 
                            {
                            "scheduled_activity", 
                            "scheduled_start_time", 
                            "scheduled_end_time"
                            }
                        )
                    ),
                {{"scheduled_start_time", Order.Ascending}}
            ),
            
            // Convert the scheduled table to a list of records so that they can be processed
            // by the List.Accumulate function later on
            scheduleRows = Table.ToRecords(scheduledTable),

            // Determine the start of the first scheduled scheduleRecord and the end of the last scheduled scheduleRecord for the entire time period in view
            shiftStart = scheduleRows{0}[scheduled_start_time],
            shiftEnd = scheduleRows{List.Count(scheduleRows) - 1}[scheduled_end_time],

            // Create a table of actual rows for the employee
            // Filter out rows where the actual activity is null
            actualTableRaw = Table.SelectRows(empTable, each [actual_activity] <> null),

            // Sort the actual table by start time in ascending order
            actualTable = 
                Table.Sort(
                    Table.SelectColumns(
                        actualTableRaw, 
                        {
                        "actual_activity", 
                        "actual_start_time", 
                        "actual_end_time"
                        }
                    ),
                {{"actual_start_time", Order.Ascending}}
            ),
            
            // Convert the actual table into a list of records
            // Each record represents a single actual row with its activity and timestamps
            // For example, an actual row might look like:
            // {[actual_activity = "Available", actual_start_time = #datetime(2024, 6, 1, 8, 5, 0), actual_end_time = #datetime(2024, 6, 1, 8, 30, 0)]}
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
                    = { 
                    [Hard Logout 08:00-08:05], 
                    [Available 08:05-08:30] 
                    }
            new state = [ Rows = newRows, Cursor = 08:30 ] <- Cursor moves to the current row's actual_end_time so it can be compared to the next row's actual_start_time

            --- Processing Row 2 (Talking, 08:30-09:00) ---
            Is 08:30 > state[Cursor] (08:30)? NO (they're equal, no gap)
                -> gapRow = {} (empty, nothing to add)
            newRows = {Hard Logout, Available} & {} & {Row 2}
                    = { 
                    [Hard Logout 08:00-08:05], 
                    [Available 08:05-08:30],
                    [Talking 08:30-09:00] 
                    }
            new state = [ Rows = newRows, Cursor = 09:00 ]

            --- Processing Row 3 (Available, 09:20-09:45) ---
            Is 09:20 > state[Cursor] (09:00)? YES
                -> there's a 09:00-09:20 gap -> build a gapRow:
                { Hard Logout, 09:00, 09:20 }
            newRows = {...3 rows so far...} & {gapRow} & {Row 3}
                    = { 
                    // 3 rows processed so far...
                    [Hard Logout 08:00-08:05], 
                    [Available 08:05-08:30],
                    [Talking 08:30-09:00], 
                    // gap row created for this processing pass
                    [Hard Logout 09:00-09:20],
                    // current actual row being processed
                    [Available 09:20-09:45] 
                    }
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

            // Fill in gaps at the start, during, and and end of the employee's shift based on their shift start and end and actual activity
            // A gap filled in at the start compares the employee's shift start for the entire time period with their first actual row's start time
            // A gap filled in during the shift compares the end time of the previous actual activity row with the start time of the current actual activity row to identify any gaps
            // A gap filled in at the end compares the end time of the last actual activity row with the employee's shift end time to identify any trailing gaps
            timelineFold = List.Accumulate(
                actualRows,
                [Rows = {}, Cursor = shiftStart],
                (state, row) =>
                    let
                        // A gapRow is created if the current row's start time is later than the Cursor, indicating a gap in activity.
                        // The Cursor starts out as the employee's shift start for the entire period, then moves through each row's actual_end_time as the timeline is built
                        // The timeline is a list of rows (records) that can be used to create a table later on
                        gapRow = if row[actual_start_time] > state[Cursor]
                            // If a gap is detected, a "Hard Logout" row is created to fill the gap
                            then {[actual_activity = "Hard Logout", actual_start_time = state[Cursor], actual_end_time = row[actual_start_time]]}
                            // If no gap is detected, an empty list is returned
                            else {},
                        // newRows combines the existing rows, any gap row, and the current actual row
                        newRows = state[Rows] & gapRow & {row}
                    in
                        [Rows = newRows, Cursor = row[actual_end_time]]
            ),

            // Trailing gap: if recorded activity stops before shiftEnd, fill it
            trailingGapRow = if timelineFold[Cursor] < shiftEnd
                then {[actual_activity = "Hard Logout", actual_start_time = timelineFold[Cursor], actual_end_time = shiftEnd]}
                else {},

            // Timeline now contains all actual rows from  our raw data
            // plus any gap rows that occurred between the start of shift and first actual_start_time
            // any gaps during the shift caused by loggouts from the queue manager system
            // and any trailing gap between the last actual_end_time and the end of the final day's shift
            timeline = timelineFold[Rows] & trailingGapRow,

            // This is where things start to get truly insane. We're about to do some recursion in Power Query!

            // Walk through each row in the gap-filled timeline in order.
            // 'state' carries the running results and the schedule block index
            // from the previous row, while 'entry' is the current actual row
            // being processed. We pass the current block index plus the entry's
            // start/end times to SplitEntry so it can decide whether the
            // activity fits in the current schedule block, spills into the next
            // one, or needs to be split across multiple blocks.
            splitFold = List.Accumulate(
                // Remember that this contains the gap-filled timeline with all actual and gap rows in order
                timeline,
                // We create an empty list and a counter that is used to keep track of the current schedule block
                [Rows = {}, BlockIndex = 0],
                (state, entry) =>
                    let
                        // entry = one record from timeline, e.g.:
                        // [actual_activity = "Phones", actual_start_time = ..., actual_end_time = ...]
                        splitResult = SplitEntry(
                            // scheduleRows = the employee's full scheduled shift broken into blocks (list of records)
                            scheduleRows,
                            // state[BlockIndex] = the current BlockIndex integer value
                            state[BlockIndex],
                            // entry[actual_activity] = the activity label from the row we are trying to place
                            entry[actual_activity],
                            // entry[actual_start_time] / entry[actual_end_time] = the time span to assign
                            entry[actual_start_time],
                            entry[actual_end_time],
                            // employeeId / employeeName = metadata copied onto every output row
                            employeeId,
                            employeeName
                        )
                    in
                        [
                            Rows = state[Rows] & splitResult[Rows],
                            // SplitEntry returns the next block index so the next actual
                            // row can resume scanning from the right place instead of
                            // re-checking earlier schedule blocks.
                            BlockIndex = splitResult[NextIndex]
                        ]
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