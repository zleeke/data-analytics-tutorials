-- What are Window Functions?

-- Every window function follows the same structure
    -- FUNCTION() OVER (PARTITION BY ... ORDER BY ...) -> only the function and the presence/absence of `ORDER BY` change.
-- PARTITION BY defines the group a row is compared within
-- ORDER BY (when present) defines the sequence used for ranking or looking at neighboring rows.

-- ==========================
-- === Business Questions ===
-- ==========================

-- Who are the top 3 sales performers in each department, and what happens when two people tie?"

-- How did each employee's sales compare month-over-month?

-- What's each employee's cumulative sales total over time, and what does their recent trend look like smoothed out