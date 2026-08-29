SELECT DISTINCT
    schedules."Employee ID"
    , schedules."Schedule Date"
    , schedules."Scheduled Activity"
    , schedules."Start Time"
    , schedules."End Time"
    , DATE_DIFF('second', schedules."Start Time", schedules."End Time") / 3600.0 AS "Scheduled Hours"
    , SUM(CASE WHEN tasks."Completed At" IS NOT NULL THEN 1 ELSE 0 END) 
        OVER (
            PARTITION BY 
                schedules."Employee ID"
                , schedules."Schedule Date"
                , schedules."Scheduled Activity"
                , schedules."Start Time"
                , schedules."End Time"
    ) as "Completed Tasks"
FROM main.employee_schedules as schedules
    LEFT OUTER JOIN main.task_completions as tasks
        ON schedules."Employee ID" = tasks."Employee ID"
        and schedules."Schedule Date" = tasks."Completed At"::DATE
        and schedules."Start Time" <= tasks."Completed At"
        and schedules."End Time" > tasks."Completed At"
WHERE
    schedules."Employee ID" = 'EMP001'
    AND schedules."Schedule Date" = '2026-07-01'
ORDER BY
    schedules."Employee ID"
    , schedules."Start Time"
    , tasks."Completed At"
;