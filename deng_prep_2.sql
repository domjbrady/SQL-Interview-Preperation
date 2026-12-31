-- Olympics SQL practice questions (intermediate to advanced)2o2

-- Q1 (Intermediate - Aggregation + HAVING):
-- Which countries have won medals in more than 20 different disciplines all-time?

SELECT
    n.country_name
    ,COUNT(DISTINCT d.discipline_name) d_counter
FROM results r
INNER JOIN events e
ON r.event_id=e.event_id
INNER JOIN disciplines d
ON e.discipline_id = d.discipline_id
INNER JOIN nocs n
ON r.noc_id = n.noc
WHERE medal IS NOT NULL
GROUP BY country_name
HAVING d_counter > 20
ORDER BY d_counter DESC;

-- Q2 (Intermediate - Conditional Aggregation):
-- For each season, what percentage of all results end in a medal vs no medal?

SELECT
    e.season
    ,COUNT(EVENT_INSTANCE_ID) as total_rows
    ,SUM(CASE WHEN r.medal IS NOT NULL THEN 1 
    WHEN r.medal IS NULL THEN 0
    END) as no_medal
    ,ROUND((no_medal/total_rows)*100,2) as percentage_w_medal
FROM results r
INNER JOIN editions e 
ON r.edition_id = e.edition_id
GROUP BY e.season
;

-- Q3 (Intermediate - Multi-join + Date logic):
-- Find all athletes who won a Gold medal at age 40 or older.

WITH step1 as (
SELECT a.athlete_id
    ,a.full_name
    ,date_of_birth
    ,medal
    ,opening_ceremony_date
FROM results r
INNER JOIN editions e
ON r.edition_id = e.edition_id
INNER JOIN athletes a
on a.athlete_id = r.athlete_id
WHERE r.medal = 'Gold'
)
SELECT *
    ,DATEDIFF('year', date_of_birth, opening_ceremony_date) AS age_at_comp
FROM step1
WHERE age_at_comp >= 40;

-- Q4 (Intermediate - CASE + Pivot-style aggregation):
-- For each sport group, show Team vs Solo event counts.
WITH Step1 as (
SELECT 
    sports_group_name,event_name,team_or_solo
FROM sport_groups sg
INNER JOIN disciplines d ON sg.sports_group_id = d.sports_group_id
INNER JOIN events e on e.discipline_id = d.discipline_id
INNER JOIN results r on r.event_id = e.event_id
GROUP BY sports_group_name,event_name,team_or_solo
)
SELECT * FROM step1
PIVOT(
    COUNT(DISTINCT event_name) FOR team_or_solo IN ('Solo','Team')
);

-- Q5 (Advanced - Subquery + NOT EXISTS):
-- Countries that competed in the modern Olympics but NEVER won Gold.
SELECT n.noc, n.country_name
FROM nocs n
LEFT JOIN results r
  ON r.noc_id = n.noc AND r.medal = 'Gold'
WHERE n.competed_in_modern_olympics = TRUE
  AND r.noc_id IS NULL
ORDER BY n.country_name;

-- Q6 (Advanced - Window Function RANK):
-- For each Summer Olympics, rank countries by medal count. Top 3 only.
WITH step1 AS (
SELECT 
    e.edition_year
    ,r.noc_id
    ,COUNT(DISTINCT r.event_instance_id) as medal_count
FROM editions e
INNER JOIN results r ON r.edition_id = e.edition_id
WHERE e.season = 'Summer' AND r.medal IS NOT NULL
GROUP BY e.edition_year, r.noc_id
)
SELECT * 
    ,RANK() OVER(PARTITION BY edition_year ORDER BY medal_count DESC) as country_rank
FROM step1
QUALIFY country_rank <=3
ORDER BY edition_year ASC, country_rank ASC
;

-- Q7 (Advanced - Window Function LAG):
-- USA gold count per Summer Olympics with period-over-period change.
WITH step1 AS (
SELECT 
    r.edition_id
    ,e.edition_year
    ,COUNT(DISTINCT event_instance_id) as gold_count
FROM results r
INNER JOIN editions e ON r.edition_id = e.edition_id
WHERE season = 'Summer' AND r.noc_id = 'USA' and medal = 'Gold'
GROUP BY r.edition_id, e.edition_year
ORDER BY edition_year DESC
)
SELECT * 
    ,gold_count - LAG(gold_count,1) OVER(ORDER BY edition_year ASC) as gold_diff
FROM step1
ORDER BY edition_year DESC
;

-- Q8 (Advanced - Running Total + ROWS BETWEEN):
-- Great Britain's cumulative medal count across Summer Olympics.

WITH step1 AS (
SELECT 
    e.edition_year
    ,COUNT(DISTINCT event_instance_id) as medal_counter
FROM results r
INNER JOIN editions e on r.edition_id = e.edition_id
WHERE r.noc_id = 'GBR' AND e.season = 'Summer' AND r.medal IS NOT NULL
GROUP BY e.edition_year
ORDER by edition_year DESC
)
SELECT * 
    ,SUM(medal_counter) OVER(ORDER BY edition_year ASC) as medal_running_sum
FROM step1
;


-- Q9 (Expert - PERCENT_RANK / NTILE):
-- Percentile rank and quartile for all medal-winning athletes.

WITH step1 AS
(SELECT 
    a.athlete_id
    ,a.full_name
    ,a.date_of_birth
    ,COUNT(DISTINCT event_instance_id) as medal_count
FROM athletes a
INNER JOIN results r on a.athlete_id = r.athlete_id
WHERE medal IS NOT NULL
GROUP BY a.athlete_id, a.full_name,a.date_of_birth
ORDER BY medal_count DESC)
SELECT *
    ,PERCENT_RANK() OVER (ORDER BY medal_count) as percentile_rank
    ,NTILE(4) OVER (ORDER BY medal_count) AS quartile
FROM step1
ORDER BY medal_count DESC, quartile DESC
;

-- Q10 (Expert - Table Calc: RATIO_TO_REPORT + Cumulative % + QUALIFY):
-- 2016 Summer Olympics: each country's share of medals, filtered to
-- only those making up the top 80% cumulatively.

WITH step1 AS (
SELECT 
    r.noc_id
    ,COUNT(DISTINCT event_instance_id) as medal_count
    ,RATIO_TO_REPORT(medal_count) OVER() as ratio_report
FROM results r
INNER JOIN editions e ON r.edition_id = e.edition_id
WHERE e.edition_year = 2016 AND e.season = 'Summer' AND r.medal IS NOT NULL
GROUP BY r.noc_id
ORDER BY medal_count DESC)

SELECT *
    ,SUM(ratio_report) OVER(ORDER BY medal_count DESC) as runningsum
FROM step1
QUALIFY runningsum <=0.8
;
