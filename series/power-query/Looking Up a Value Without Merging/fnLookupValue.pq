let
    FunctionType = type function (
        valueToFind as (type any meta [
            Documentation.FieldCaption = "Value to Find",
            Documentation.FieldDescription = "The value to search for, e.g. a value from the current row such as [Product Name]. If using this function in conjunction with the Table.AddColumn function, the Lookup Value must be referenced as a [Column] in hard brackets to ensure the function works properly. If using this function within Table.TransformColumns to transform the column's value directly, reference the Lookup Value by entering an underscore ""_"" for this parameter.",
            Documentation.SampleValues = {"[Product Name]"}
        ]),
        lookupTable as (type table meta [
            Documentation.FieldCaption = "Lookup Table",
            Documentation.FieldDescription = "The dimension/reference table to search, e.g. your 'product_dimension' query"
        ]),
        lookupColumn as (type text meta [
            Documentation.FieldCaption = "Lookup Column",
            Documentation.FieldDescription = "Name of the column in Lookup Table that holds the values to match Lookup Value against. This column should not be referenced in hard brackets, but rather as text.",
            Documentation.SampleValues = {"Product Name"}
        ]),
        returnColumn as (type text meta [
            Documentation.FieldCaption = "Return Column",
            Documentation.FieldDescription = "Name of the column in Lookup Table to return when a match is found. This column should not be referenced in hard brackets, but rather as text.",
            Documentation.SampleValues = {"Product ID"}
        ]),
        optional defaultValue as (type any meta [
            Documentation.FieldCaption = "Default Value",
            Documentation.FieldDescription = "Value to return when no match is found. Defaults to null if omitted.",
            Documentation.SampleValues = {"Defaults to null if omitted"}
        ])
    ) as any meta [
        Documentation.Name = "fnLookupValue",
        Documentation.Description = "Performs a VLOOKUP/XLOOKUP-style lookup against another table without merging queries. Converts Lookup Table into an in-memory record (via Record.FromTable), keyed on Lookup Column, then uses Record.FieldOrDefault to safely return the matching Return Column value - or Default Value if there's no match."
    ],

    fnLookupValueImpl = (valueToFind as any, lookupTable as table, lookupColumn as text, returnColumn as text, optional defaultValue as any) as any =>
        let
            // Record.FromTable requires a table with exactly two columns named "Name" and "Value" -
            // rename the caller's key/value columns to match, without touching the original query
            RenamedColumns = Table.RenameColumns(lookupTable, {{lookupColumn, "Name"}, {returnColumn, "Value"}}),
            TrimmedTable = Table.SelectColumns(RenamedColumns, {"Name", "Value"}),

            // Build the record in memory - this only exists for the life of this function call
            LookupRecord = Record.FromTable(TrimmedTable),

            // Safely pull the field matching lookupValue, falling back to defaultValue if there's no match
            Result = Record.FieldOrDefault(LookupRecord, valueToFind, defaultValue)
        in
            Result,

    // Attach the documentation type above to the implementation so Power Query's
    // UI can display parameter captions, descriptions, sample values, and examples
    fnLookupValue = Value.ReplaceType(fnLookupValueImpl, FunctionType)
in
    fnLookupValue