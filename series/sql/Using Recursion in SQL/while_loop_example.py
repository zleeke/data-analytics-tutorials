# 1. Initialize a counter variable
# Setting n = 1 here is similar to the anchor member in our recursive CTE
n = 1

# 2. Set the condition
# This while loop is similar to the recursive member in our recursive CTE
# Every time the loop runs, it checks if n is less than or equal to 5
    # If it is, then it adds 1 to n and runs the loop again
# Once n is greater than 5, the loop terminates
while n <= 5:
    print(f"Iteration number: {n}")
    
    # 3. Update the variable (Crucial step!)
    n += 1 

print("Loop finished!")
