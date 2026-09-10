/*
What Do We Need to Know About Recursion?
    - Self-referential: An object, process, or function refers to or contains a smaller version of itself.
    - Useful for Solving Large Problems: Solve large problems by breaking them into identical, smaller subproblems.
    - Termination Condition: Every recursive process needs a stopping point (or Termination Condition) to prevent an infinite loop.
*/

-- Below is code to illustrate the basics of a recursive CTE
with recursive -- This is important. Without 'recursive', the query won't work in DuckDB
recursive_cte as (
    -- This is the first part of our recursive CTE -> The Anchor Member
    -- It creates the starting state that we will build from
    -- It is only run once
    select
        1 as n
    
    -- This combines the Anchor Member's output with the rows produced
    -- by each iteration of the Recursive Member.
    union all

    -- This is the Recursive Member. This is the part of the recursive CTE that loops.
    -- The current iteration uses the row or set of rows from the previous iteration
    -- and continues until no row or set of rows is produced.
    select
        n + 1
    from
        recursive_cte
    -- This acts as the termination condition. 
    -- You need a condition or another mechanism that guarantees an iteration eventually produces zero rows.
    -- Otherwise, the query may recurse indefinitely or hit the engine's recursion limit.
    where 
        n < 5
)
select * from recursive_cte;

/*
| Iteration | n | Explanation |
| --------- | - | ----------- |
| 0         | 1 | Anchor member creates starting state
| 1         | 2 | Recursive member ingests starting state, checks 1 < 5, adds 1 to n (1) to get 2
| 2         | 3 | Recursive member ingests previous row, checks 2 < 5, adds 1 to n (2) to get 3
| 3         | 4 | Recursive member ingests previous row, checks 3 < 5, adds 1 to n (3) to get 4
| 4         | 5 | Recursive member ingests previous row, checks 4 < 5, adds 1 to n (4) to get 5
| 5         |   | Recursive member ingests previous row, checks 5 < 5, termination condition is triggered
                  and no row is produced 
*/



/*
1st -> Starting state is initialized (Iteration 0):
    - The Anchor Member 'select 1 as n' produces the starting state that the Recursive Member will use.
    - The output of the Anchor Member can be a row or set of rows across one or many columns.
    - In our example, the Anchor Member produces a single row within column 'n' with the value 1.
    - Another way to think of it is the Anchor Member produces [n = 1].

2nd -> Recursive Member begins producing rows:
    - For the first iteration (loop) of the Recursive Member, it uses the initial starting state created by the Anchor Member [n = 1] as its input.
    - It's important to note here that the Recursive Member is not modifying the Anchor Member. It uses the Anchor Member's output as its initial input and produces additional rows that are appended to the Anchor Member's output by UNION ALL.
    - For subsequent iterations, the Recursive Member uses the output of the prior iteration as its input. It is important to note again here that the input of the Recursive Member can be a single row or a set of rows. The Recursive Member continues to run until an iteration produces no rows.
    - The WHERE clause acts as the termination condition. It is evaluated for every row in the input. If the input contains a set of rows, the WHERE clause filters them individually. Rows that meet the condition can produce rows in the current iteration; rows that do not meet it get dropped. Once an iteration produces zero rows, the recursion stops. This is typically accomplished when no input rows meet the termination condition, but other parts of the recursive member can also produce zero rows, like join conditions. The recursive CTE then returns the final result: the Anchor Member's starting state combined with all rows produced by the Recursive Member.
    - Iteration 1:
        - The Recursive Member ingests the starting state created by the Anchor Member [n = 1].
        - The WHERE clause filters the input row from the Anchor Member, and the condition 1 < 5 is met.
        - The select clause is performed and a new row is created using n + 1. The new row created is [n = 2].
        - UNION ALL is performed, and the Recursive CTE now contains column n with row values 1 and 2.
    - Iteration 2:
        - The Recursive Member ingests the prior row from the previous iteration [n = 2].
        - The WHERE clause condition 2 < 5 is met.
        - The SELECT clause is then evaluated, creating a new row [n = 3].
        - UNION ALL is performed, and the Recursive CTE now contains column n with row values 1, 2, and 3.
    - Iteration 3:
        - The Recursive Member ingests the prior row from the previous iteration [n = 3].
        - The WHERE clause condition 3 < 5 is met.
        - The SELECT clause is then evaluated, creating a new row [n = 4].
        - UNION ALL is performed, and the Recursive CTE now contains column n with row values 1, 2, 3, and 4.
    - Iteration 4:
        - The Recursive Member ingests the prior row from the previous iteration [n = 4].
        - The WHERE clause condition 4 < 5 is met.
        - The SELECT clause is then evaluated, creating a new row [n = 5].
        - UNION ALL is performed, and the Recursive CTE now contains column n with row values 1, 2, 3, 4, and 5.
    - Iteration 5:
        - The Recursive Member ingests the prior row from the previous iteration [n = 5].
        - The WHERE clause condition 5 < 5 is NOT met, so this iteration produces no output rows. Because there are no rows available for another iteration, the recursion stops.
        - The output of the previous iteration remains unchanged and is the final output of the recursive CTE: column n with row values 1, 2, 3, 4, and 5.
*/
