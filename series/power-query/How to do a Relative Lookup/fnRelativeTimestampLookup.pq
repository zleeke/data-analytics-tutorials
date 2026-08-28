let
    FunctionType = type function (
        leftTable as (type table meta [
            Documentation.FieldCaption = "Left Table (this will be the name of the prior step in your query)",
            Documentation.FieldDescription = "The step (table) within the current query to join from, e.g. a schedule table containing one row per employee per scheduled shift. Reference this as the actual prior step name in your query, not as text.",
            Documentation.SampleValues = {"Employee_Schedule_Step"}
        ]),
        leftTableKeyColumns as (type text meta [
            Documentation.FieldCaption = "Left Table Key Columns",
            Documentation.FieldDescription = "Comma-separated list of column names from Prior Step used to match records to Right Table, e.g. an employee identifier and a date. Enter as plain text, separated by commas - do not use hard brackets or curly braces.",
            Documentation.SampleValues = {"Employee ID, Schedule Date"}
        ]),
        rightTable as (type table meta [
            Documentation.FieldCaption = "Right Table",
            Documentation.FieldDescription = "The table containing timestamped records to match against the Left Table, e.g. a query of task completions or transactions.",
            Documentation.SampleValues = {"task_completions"}
        ]),
        rightTableKeyColumns as (type text meta [
            Documentation.FieldCaption = "Right Table Key Columns",
            Documentation.FieldDescription = "Comma-separated list of column names from Right Table used to match records to Prior Step, in the same order as Left Table Key Columns. Enter as plain text, separated by commas - do not use hard brackets or curly braces.",
            Documentation.SampleValues = {"Employee ID, Completed Date"}
        ]),
        timestampFromRightTableName as (type text meta [
            Documentation.FieldCaption = "Right Table Timestamp Column",
            Documentation.FieldDescription = "Name of the column in Right Table that holds the timestamp used to test whether a record falls within the range. This column should not be referenced in hard brackets, but rather as text.",
            Documentation.SampleValues = {"Completed At"}
        ]),
        startTimestampColumnName as (type text meta [
            Documentation.FieldCaption = "Start Timestamp Column from Left Table",
            Documentation.FieldDescription = "Name of the column in Prior Step marking the start of the valid time range for each row. This column should not be referenced in hard brackets, but rather as text.",
            Documentation.SampleValues = {"Shift Start"}
        ]),
        endTimestampColumnName as (type text meta [
            Documentation.FieldCaption = "End Timestamp Column from Left Table",
            Documentation.FieldDescription = "Name of the column in Prior Step marking the end of the valid time range for each row. This column should not be referenced in hard brackets, but rather as text.",
            Documentation.SampleValues = {"Shift End"}
        ])
    ) as table meta [
        Documentation.Name = "fnRelativeTimestampLookup",
        Documentation.Description = "Performs a 'relative' lookup that matches records by key AND by a timestamp falling inside a date/time range - something a normal merge/join can't do on its own." &
            "#(lf)#(lf)Think of it like this: imagine a table of employee SHIFTS (Employee ID, Shift Start, Shift End) and a separate table of task COMPLETIONS (Employee ID, Completed At). A regular join can match rows on Employee ID, but it has no way to say 'only bring in completions that happened between the shift's start and end time.'" &
            "#(lf)#(lf)This function does exactly that: for each shift, it looks at every completion for that same employee, and keeps only the ones whose 'Completed At' timestamp falls between 'Shift Start' and 'Shift End' - discarding completions from other shifts or other days." &
            "#(lf)#(lf)The result is one row per shift, with a nested table (FilteredRecords) containing just the completions that actually happened during that window." &
            "#(lf)#(lf)Under the hood: Table.NestedJoin() first matches on the key columns (e.g. Employee ID), then a per-row filter narrows the nested matches down using the timestamp range."
    ],

    fnRelativeTimestampLookupImpl = (
        leftTable as table,
        leftTableKeyColumns as text,
        rightTable as table,
        rightTableKeyColumns as text,
        timestampFromRightTableName as text,
        startTimestampColumnName as text,
        endTimestampColumnName as text
    ) as table =>
        let
            leftKeyList = List.Transform(Text.Split(leftTableKeyColumns, ","), Text.Trim),
            rightKeyList = List.Transform(Text.Split(rightTableKeyColumns, ","), Text.Trim),

            joined = Table.NestedJoin(
                leftTable, leftKeyList,
                rightTable, rightKeyList,
                "MatchedRecords", JoinKind.LeftOuter
            ),

            filtered = Table.AddColumn(joined, "FilteredRecords", each
                let
                    currentRow = _,
                    startTime = Record.Field(currentRow, startTimestampColumnName),
                    endTime = Record.Field(currentRow, endTimestampColumnName),
                    nested = Record.Field(currentRow, "MatchedRecords")
                in
                    Table.SelectRows(nested, each
                        Record.Field(_, timestampFromRightTableName) >= startTime
                        and Record.Field(_, timestampFromRightTableName) <= endTime
                    ),
                type table
            ),

            cleaned = Table.RemoveColumns(filtered, {"MatchedRecords"})
        in
            cleaned,

    fnRelativeTimestampLookup = Value.ReplaceType(fnRelativeTimestampLookupImpl, FunctionType)
in
    fnRelativeTimestampLookup