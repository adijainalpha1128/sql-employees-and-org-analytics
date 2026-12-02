/* Problem Statement - HR has one employee table with salaries and managers. 
They want to know who is paid above or below their department average, who the top earners are, 
how long people have stayed, and who reports to whom (including indirect reports).*/

DROP SCHEMA IF EXISTS hr CASCADE;
CREATE SCHEMA hr;
SET search_path = hr;

CREATE TABLE employees (
    emp_id      INT PRIMARY KEY,
    emp_name    TEXT NOT NULL,
    department  TEXT,
    manager_id  INT REFERENCES employees(emp_id),
    salary      NUMERIC(12,2),
    hire_date   DATE
);
INSERT INTO employees VALUES (1, 'Employee 1 (CEO)', 'Management', NULL, 250000, '2012-04-01');
INSERT INTO employees
SELECT i, 'Employee ' || i,
       (ARRAY['Engineering','Sales','HR','Finance'])[1 + (i % 4)],
       CASE WHEN i <= 5 THEN 1 ELSE 2 + ((i - 6) % 4) END,
       40000 + ((i * 7919) % 90000),
       DATE '2015-01-01' + ((i * 97) % 3000)
FROM generate_series(2, 40) AS i;

SET search_path = hr;

-- Salary rank within department
SELECT * FROM employees;
SELECT department, emp_name, salary,
	DENSE_RANK() OVER(PARTITION BY department ORDER BY salary DESC) AS dept_rank
FROM employees
ORDER BY department, dept_rank;

-- Top 2 earners per department
SELECT * FROM
(SELECT department,emp_name,salary,
	ROW_NUMBER()OVER(PARTITION BY department ORDER BY salary DESC)AS rn
	FROM employees
	)
WHERE rn <= 2
ORDER BY department, rn;

-- Employees earning above their department average
SELECT e.emp_name, e.department, e.salary, ROUND(d.avg_salary,2) AS dept_avg
FROM employees e
JOIN (SELECT department, AVG(salary) AS avg_salary
		FROM employees GROUP BY department) d
	ON e.department = d.department
WHERE e.salary > d.avg_salary
ORDER BY e.department, e.salary DESC;

-- Tenure Bands
SELECT CASE
			WHEN age(CURRENT_DATE, hire_date) < INTERVAL '3 years' THEN '0-3 yrs'
			WHEN age(CURRENT_DATE, hire_date) < INTERVAL '6 years' THEN '3-6 yrs'
			ELSE '6+ yrs'
		END AS tenure_band,
		COUNT(*) AS headcount,
		ROUND(AVG(salary),2) AS avg_salary
FROM employees
GROUP BY 1
ORDER BY 1;

-- Employees and their manager names
SELECT e.emp_name AS employee, m.emp_name AS manager
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.emp_id
ORDER BY e.emp_id;

-- Org path with level and path
WITH recursive org AS (
SELECT emp_id, emp_name, manager_id, 1 AS level, emp_name::text AS path
FROM employees
WHERE manager_id IS NULL
UNION ALL
SELECT e.emp_id, e.emp_name,e.manager_id,o.level + 1, o.path || '>'|| e.emp_name
FROM employees e
JOIN org o ON e.manager_id = o.emp_id
)
SELECT level, path FROM org ORDER BY path;

-- Total Reports (direct + indirect) per manager
WITH RECURSIVE tree AS (
    SELECT emp_id AS manager, emp_id AS member FROM employees
    UNION ALL
    SELECT t.manager, e.emp_id
    FROM tree t
    JOIN employees e ON e.manager_id = t.member
)
SELECT m.emp_name AS manager, COUNT(*) - 1 AS total_reports
FROM tree t JOIN employees m ON m.emp_id = t.manager
GROUP BY m.emp_name
HAVING COUNT(*) - 1 > 0
ORDER BY total_reports DESC;