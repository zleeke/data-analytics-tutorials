(dt as nullable datetime) as nullable datetime =>
    if dt = null then
        null
    else
        #datetime(
            Date.Year(dt),
            Date.Month(dt),
            Date.Day(dt),
            Time.Hour(Time.From(dt)),
            Time.Minute(Time.From(dt)),
            Number.RoundDown(Time.Second(Time.From(dt)), 0)
        )