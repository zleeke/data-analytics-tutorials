    select
        cast(null as varchar) as employee_id
        , cast(null as varchar) employee_name
        , hire_date
        , department
        , cast(null as varchar) as manager_id
        , cast(null as varchar) as manager_name
        , cast(null as varchar) as supervisor_id
        , cast(null as varchar) as supervisor_name
        , employee_id as director_id
        , employee_name as director_name
        , 1 as level
        , [employee_id] as path
    from main.employees
    where 
        leader_id is null
;

with recursive 
org_cte as (
    select
        employee_id
        , employee_name
        , hire_date
        , department
        , cast(null as varchar) as manager_id
        , cast(null as varchar) as manager_name
        , cast(null as varchar) as supervisor_id
        , cast(null as varchar) as supervisor_name
        , employee_id as director_id
        , employee_name as director_name
        , 1 as level
        , [employee_id] as path
    from main.employees
    where 
        leader_id is null

    union all

    select
        e.employee_id
        , e.employee_name
        , e.hire_date
        , e.department
        -- lock in manager when stepping down from the director level
        , case when o.level = 1 then e.employee_id else o.manager_id end as manager_id
        , case when o.level = 1 then e.employee_name else o.manager_name end as manager_name
        -- lock in supervisor when stepping down from the manager level
        , case when o.level = 2 then e.employee_id else o.supervisor_id end as supervisor_id
        , case when o.level = 2 then e.employee_name else o.supervisor_name end as supervisor_name
        , o.director_id
        , o.director_name
        , o.level + 1
        , o.path || [e.employee_id]
    from main.employees as e
        inner join org_cte as o
            on e.leader_id = o.employee_id
    where 
        o.level < 4
        and not list_contains(o.path, e.employee_id)
)
select
    employee_id
    , employee_name
    , hire_date
    , department
    , supervisor_id
    , supervisor_name
    , manager_id
    , manager_name
    , director_id
    , director_name
    , level
from org_cte
where 
    level = 4
order by 
    director_name
    , manager_name
    , supervisor_name
    , employee_name
;