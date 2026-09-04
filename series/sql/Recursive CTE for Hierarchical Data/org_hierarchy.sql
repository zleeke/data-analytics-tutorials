-- Below is code to illustrate the basics of a recursive CTE
with recursive -- This is important. Without 'recursive', the query won't work
recursive_cte as (
    -- This is the first part of our recursive CTE - the anchor member
    -- It creates the starting state that we will build from
    -- It is only run once
    select
        1 as n
    
    union all -- This combines (appends) the anchor member with the recursive member

    -- This is the recursive member. Each pass takes the previous pass's rows
    -- and produces the next set of rows, until the where condition is false.
    -- It's very important to set a stop condition, otherwise the recursion
    -- will run forever.
    -- It runs repeatedly untily no new rows are produced
    select
        n + 1
    from
        recursive_cte
    where 
        n < 10
)
select * from recursive_cte;

with recursive 
org_cte as (
    select
        employee_id,
        employee_name,
        hire_date,
        department,
        1 as level,
        [employee_id] as path,
        employee_id as director_id,
        employee_name as director_name,
        cast(null as varchar) as manager_id,
        cast(null as varchar) as manager_name,
        cast(null as varchar) as supervisor_id,
        cast(null as varchar) as supervisor_name
    from main.employees
    where leader_id is null

    union all

    select
        e.employee_id,
        e.employee_name,
        e.hire_date,
        e.department,
        o.level + 1,
        o.path || [e.employee_id],
        o.director_id,
        o.director_name,
        -- lock in manager when stepping down from the director level
        case when o.level = 1 then e.employee_id else o.manager_id end,
        case when o.level = 1 then e.employee_name else o.manager_name end,
        -- lock in supervisor when stepping down from the manager level
        case when o.level = 2 then e.employee_id else o.supervisor_id end,
        case when o.level = 2 then e.employee_name else o.supervisor_name end
    from main.employees e
    join org_cte o
      on e.leader_id = o.employee_id
    where o.level < 4
      and not list_contains(o.path, e.employee_id)
)
select
    employee_id,
    employee_name,
    hire_date,
    department,
    supervisor_id,
    supervisor_name,
    manager_id,
    manager_name,
    director_id,
    director_name
from org_cte
where level = 4
order by director_name, manager_name, supervisor_name, employee_name;