select * from main.employees;

with recursive 
employee_levels as (
    select
        employee_id
        , 1 as level
    from
        main.employees
    where 
        leader_id is null

    union all

    select
        employees.employee_id
        , employee_levels.level + 1 as level
    from employee_levels as employee_levels
        inner join main.employees as employees
            on employee_levels.employee_id = employees.leader_id
)
select
level
, count(*) as headcount
from employee_levels
group by level
order by level
;

with recursive
employee_dimension as (
    select
        employee_id
        , employee_name
        , department
        , hire_date
        , cast(null as varchar) as supervisor_id
        , cast(null as varchar) as supervisor_name
        , cast(null as varchar) as manager_id
        , cast(null as varchar) as manager_name
        , employee_id as director_id
        , employee_name as director_name
        , 1 as level
    from
        main.employees
    where
        leader_id is null

    union all

    select
        employees.employee_id
        , employees.employee_name
        , employees.department
        , employees.hire_date
        , case when employee_dimension.level = 2 then employees.employee_id else employee_dimension.supervisor_id end as supervisor_id
        , case when employee_dimension.level = 2 then employees.employee_name else employee_dimension.supervisor_name end as supervisor_name
        , case when employee_dimension.level = 1 then employees.employee_id else employee_dimension.manager_id end as manager_id
        , case when employee_dimension.level = 1 then employees.employee_name else employee_dimension.manager_name end as manager_name
        , employee_dimension.director_id
        , employee_dimension.director_name
        , employee_dimension.level + 1 as level
    from employee_dimension as employee_dimension
        inner join main.employees as employees
            on employee_dimension.employee_id = employees.leader_id
)
select 
        employee_id
        , employee_name
        , department
        , hire_date
        , supervisor_id
        , supervisor_name
        , manager_id
        , manager_name
        , director_id
        , director_name
from employee_dimension 
where 
    level = 4
order by
    director_name
    , manager_name
    , supervisor_name
    , employee_name
;