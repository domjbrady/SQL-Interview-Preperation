-- 10 pivot and table calculation questions using the Olympics schema
-- Co-authored with CoCo

-- =============================================================================
-- Q1 (Medium) - PIVOT basics
-- Pivot the EDITIONS table to show total_participants by season (Summer/Winter)
-- for each host city. Rows = host_city, Columns = season values.
-- Hint: Use Snowflake's PIVOT syntax.
-- =============================================================================
SELECT 
    host_city
    ,"'Summer'" as Summer
    ,"'Winter'" as Winter
FROM editions
PIVOT(
    SUM(total_participants) FOR season IN ('Summer','Winter')
)
;
-- =============================================================================
-- Q2 (Medium) - Conditional pivot
-- Create a medal summary per athlete showing Gold, Silver, and Bronze as
-- separate columns (not rows). Only include athletes with 5+ total medals.
-- Tables: RESULTS, ATHLETES
-- Hint: PIVOT or conditional aggregation with CASE.
-- =============================================================================
WITH step1 AS (
SELECT 
    a.athlete_id
    ,full_name
    ,r.medal
FROM athletes a
INNER JOIN results r ON a.athlete_id = r.athlete_id
WHERE medal IS NOT NULL
)
,step2 AS (
SELECT * 
FROM step1
PIVOT (
    COUNT(medal) for medal IN ('Gold','Silver','Bronze')
))
SELECT
    athlete_id
    ,full_name
    ,"'Gold'" as Gold
    ,"'Silver'" as Silver
    ,"'Bronze'" as Bronze
    ,Gold+Silver+Bronze as total_medals
FROM step2
WHERE total_medals>=5
ORDER BY total_medals DESC
;
-- =============================================================================
-- Q3 (Hard) - Running total with window function
-- For the United States (NOC = 'USA'), calculate a running total of gold medals
-- across editions (ordered by edition_year). Show edition_year, golds_that_year,
-- and cumulative_golds.
-- Tables: RESULTS, EDITIONS, NOCS
-- =============================================================================
WITH step1 AS (
SELECT 
    n.noc
    ,MAX(r.medal) as medal
    ,e.edition_year
    ,r.event_instance_id
FROM results r 
INNER JOIN editions e ON r.edition_id = e.edition_id
INNER JOIN nocs n ON n.noc = r.noc_id
WHERE n.noc = 'USA' and medal = 'Gold'
GROUP BY r.event_instance_id,n.noc,e.edition_year)
,step2 AS (
SELECT 
    noc
    ,edition_year
    ,COUNT(medal) as medal_counter
FROM step1
GROUP BY noc, edition_year)
SELECT * 
    ,SUM(medal_counter) OVER(ORDER BY edition_year ASC) as running_total
FROM step2
ORDER BY edition_year DESC
;
-- =============================================================================
-- Q4 (Hard) - LAG/LEAD comparison
-- For each Summer edition, show total_participants and the percentage change
-- from the previous Summer edition. Use LAG to reference the prior row.
-- Tables: EDITIONS
-- =============================================================================
SELECT 
    season
    ,edition_year
    ,total_participants
    ,LAG(total_participants,1,NULL)OVER(ORDER BY edition_year ASC) as py_participants
    ,total_participants-py_participants as delta
    ,ROUND(((delta/py_participants)*100),1) as perc_change
FROM editions
WHERE season = 'Summer'
ORDER BY edition_year DESC
;
-- =============================================================================
-- Q5 (Hard) - NTILE / percentile bucketing
-- Assign all athletes who have won at least one medal into quartiles (4 buckets)
-- based on their total medal count. Show the quartile, min/max/avg medals in
-- each bucket, and how many athletes fall into each.
-- Tables: RESULTS, ATHLETES
-- =============================================================================
WITH step1 AS (
SELECT 
    a.athlete_id
    ,a.full_name
    ,COUNT(medal) medal_counter
    ,NTILE(4)OVER(ORDER BY medal_counter DESC) as quarts
FROM results r
INNER JOIN athletes a on a.athlete_id = r.athlete_id
WHERE medal IS NOT NULL
GROUP BY a.athlete_id,a.full_name)
SELECT 
    quarts
    ,COUNT(athlete_id)
    ,MIN(medal_counter)
    ,MAX(medal_counter)
    ,ROUND(AVG(medal_counter),1)
FROM step1
GROUP BY quarts
;
-- =============================================================================
-- Q6 (Very Hard) - Dynamic unpivot
-- The EDITIONS table has both TOTAL_MEDALS, TOTAL_DISCIPLINES, TOTAL_PARTICIPANTS,
-- and TOTAL_COUNTRIES as separate columns. UNPIVOT these into rows so the output
-- has columns: edition_year, host_city, metric_name, metric_value.
-- Only include editions from 2000+.
-- Hint: Snowflake UNPIVOT syntax.
-- =============================================================================
WITH step1 AS (
SELECT * FROM editions
UNPIVOT(
    measure_values FOR measure_names IN (total_medals,total_disciplines,total_participants,total_countries)
)
)
SELECT 
    edition_year
    ,host_city
    ,measure_names
    ,measure_values
FROM step1
WHERE edition_year>=2000
;
-- =============================================================================
-- Q7 (Very Hard) - Percent of total with window frames
-- For each discipline, calculate each country's gold medal count AND that
-- country's share as a percentage of the discipline's total golds.
-- Only show countries contributing >= 10% of a discipline's golds.
-- Tables: RESULTS, EVENTS, DISCIPLINES, NOCS
-- =============================================================================
WITH step1 AS (
SELECT 
    event_instance_id
    ,noc_id
    ,MAX(medal) as medal
    ,d.discipline_id
    ,discipline_name
FROM disciplines d
INNER JOIN events e ON d.discipline_id = e.discipline_id
INNER JOIN results r on r.event_id = e.event_id
WHERE medal = 'Gold'
GROUP BY event_instance_id,d.discipline_id,d.discipline_name,noc_id)
,step2 AS (
SELECT 
    noc_id
    ,COUNT(medal) as medals
    ,discipline_id
    ,discipline_name
FROM step1
GROUP BY noc_id,discipline_id,discipline_name)
,step3 AS (
SELECT
    COUNT(medal) as total_medals
    ,discipline_id
    ,discipline_name
FROM step1
GROUP BY discipline_id,discipline_name)
SELECT
    noc_id
    ,medals
    ,total_medals
    ,ROUND((medals/total_medals)*100,1) as perc_total_gold
    ,step2.discipline_id
    ,step2.discipline_name
FROM step2
INNER JOIN step3 ON step2.discipline_id = step3.discipline_id
WHERE perc_total_gold >=10;
;

-- =============================================================================
-- Q8 (Very Hard) - Year-over-year pivot with ranking
-- Create a pivot showing the top 5 countries' gold medal counts across decades
-- (1900s, 1910s, 1920s, ... 2020s) as columns. Rows = country.
-- Only include the 5 countries with the most all-time golds.
-- Tables: RESULTS, EDITIONS, NOCS
-- Hint: Use FLOOR(edition_year/10)*10 for decade, then PIVOT.
-- =============================================================================
WITH step1 AS (
SELECT 
    e.edition_year
    ,n.noc
    ,n.country_name
    ,r.event_instance_id
    ,MAX(r.medal) as Golds
FROM editions e
INNER JOIN results r ON e.edition_id = r.edition_id
INNER JOIN nocs n ON n.noc = r.noc_id
WHERE medal = 'Gold'
GROUP BY e.edition_year,n.noc,n.country_name,r.event_instance_id)
,step2 AS (
SELECT 
    left(CAST(edition_year AS string),3)||'0' as decade
    ,noc
    ,country_name
    ,COUNT(Golds) AS gold_count
FROM step1
GROUP BY decade, noc,country_name
),
step3 AS (
SELECT *
    ,RANK()OVER(PARTITION BY decade ORDER BY gold_count DESC) as ranked
FROM step2
QUALIFY ranked <= 5)
,step4 AS (
    SELECT decade, noc, ranked FROM step3
)
SELECT decade, "1", "2", "3", "4", "5"
FROM step4
PIVOT(
    MAX(noc) FOR ranked IN (1, 2, 3, 4, 5)
)
ORDER BY decade
-- 
