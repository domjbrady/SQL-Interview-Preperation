-- 10 intermediate/tricky Olympics questions: pivots, unpivots, table calcs, all tables
-- Co-authored with CoCo

USE DATABASE TIL_DATA_ENGINEERING;
USE SCHEMA OLYMPICS;

-- =============================================================================
-- Q1 (Medium) - UNPIVOT + ATHLETES
-- The ATHLETES table has HEIGHT_CM and WEIGHT_KG as separate columns. UNPIVOT
-- them into rows (metric_name, metric_value) for athletes who have won gold.
-- Show athlete name, metric_name, metric_value. Exclude NULLs.
-- Tables: ATHLETES, RESULTS
-- =============================================================================
WITH step1 AS (
SELECT 
    a.athlete_id
    ,a.full_name
    ,height_cm
    ,weight_kg
FROM athletes a
INNER JOIN results r on a.athlete_id = r.athlete_id
WHERE medal = 'Gold'
GROUP BY a.athlete_id,a.full_name,height_cm,weight_kg)
SELECT * FROM step1
UNPIVOT(
    measure_values FOR measure_names IN (height_cm,weight_kg)
)
WHERE measure_values IS NOT NULL;
-- =============================================================================
-- Q2 (Medium) - PIVOT + EDITIONS
-- Pivot the EDITIONS table to show the number of editions per decade (rows)
-- broken out by season (columns). Use FLOOR(edition_year/10)*10 for decade.
-- Tables: EDITIONS
-- =============================================================================
WITH step1 AS (
SELECT 
    edition_id 
    ,season
    ,LEFT(CAST(edition_year AS string),3)||'0' as decade
FROM editions)
SELECT 
    decade
    ,"'Summer'" as summer
    ,"'Winter'" as winter
FROM step1
PIVOT(
    COUNT(edition_id) FOR season IN ('Summer','Winter')
)
ORDER BY decade DESC;

-- =============================================================================
-- Q3 (Medium-Hard) - DENSE_RANK + NOCS + RESULTS
-- For each country, calculate total medals won across all editions.
-- Assign a dense rank. Show countries ranked 10-20 only.
-- Tables: RESULTS, NOCS
-- =============================================================================
WITH step1 AS (
SELECT 
    n.noc
    ,n.country_name
    ,MAX(r.medal) as medal
    ,r.edition_id
    ,r.event_instance_id
FROM results r
INNER JOIN nocs n ON n.noc = r.noc_id
WHERE medal IS NOT NULL
GROUP BY n.noc,n.country_name,r.edition_id,r.event_instance_id)
SELECT 
    noc
    ,country_name
    ,COUNT(medal) as medal_count
    ,RANK()OVER(ORDER BY medal_count DESC) as ranking
FROM step1
GROUP BY noc,country_name
QUALIFY ranking >=10 AND ranking <= 20 
ORDER BY medal_count DESC;


-- =============================================================================
-- Q4 (Hard) - PIVOT medal type by sex
-- Create a pivot showing total Gold, Silver, and Bronze medals broken down
-- by athlete sex (Male/Female) as columns. Output should have 6 value columns:
-- Male_Gold, Male_Silver, Male_Bronze, Female_Gold, Female_Silver, Female_Bronze.
-- Hint: Concatenate sex and medal before pivoting, or use conditional aggregation.
-- Tables: RESULTS, ATHLETES
-- =============================================================================
WITH step1 AS (
SELECT 
    sex||'_'||medal as measure_name
FROM results r
INNER JOIN athletes a on a.athlete_id = r.athlete_id
WHERE medal IS NOT NULL)
SELECT * FROM step1
PIVOT(
    COUNT(measure_name) FOR measure_name IN ('Male_Gold','Male_Silver','Male_Bronze','Female_Gold','Female_Silver','Female_Bronze')
)
;
-- =============================================================================
-- Q5 (Hard) - FIRST_VALUE / LAST_VALUE + EDITIONS
-- For each season, show each edition alongside the host city of the first ever
-- edition, the previous edition's host city, and the next edition's host city.
-- Tables: EDITIONS
-- =============================================================================
WITH first_edition AS (
SELECT 
    host_city as first_host
    ,1 as joinkey
FROM editions
WHERE edition_year = (SELECT MIN(edition_year) FROM editions)
)
,step2 AS (
SELECT
    edition_id
    ,edition_year
    ,host_city
    ,first_host
    ,1 as joinkey
FROM editions
INNER JOIN first_edition ON first_edition.joinkey=joinkey)
SELECT  
    first_host
    ,host_city
    ,LAG(host_city,1)OVER(ORDER BY edition_id) as previous_host
    ,LAG(host_city,-1)OVER(ORDER BY edition_id) as next_host
FROM step2

;
-- =============================================================================
-- Q6 (Hard) - Ratio to report + SPORT_GROUPS + DISCIPLINES
-- For each sport group, calculate what percentage of its disciplines are
-- currently Olympic vs non-Olympic. Show sport_group_name, total_disciplines,
-- olympic_count, non_olympic_count, and olympic_percentage.
-- Tables: DISCIPLINES, SPORT_GROUPS
-- =============================================================================
WITH step1 AS (
SELECT
    d.discipline_id
    ,discipline_name
    ,discipline_olympic_status
    ,sg.sports_group_id
    ,sports_group_name
FROM sport_groups sg
INNER JOIN disciplines d ON d.sports_group_id = sg.sports_group_id)
SELECT 
    COUNT(discipline_id) as total_disciplines
    ,SUM(CASE WHEN discipline_olympic_status = TRUE THEN 1 END) as current_olympic
    ,(current_olympic/total_disciplines)*100 as perc_olympic
    ,sports_group_id
    ,sports_group_name

FROM step1
GROUP BY sports_group_id,sports_group_name
;
-- =============================================================================
-- Q7 (Very Hard) - PIVOT decades + UNPIVOT metrics
-- First, calculate both total_golds and total_medals per country per decade.
-- Then UNPIVOT those two metrics into rows (metric_name, metric_value).
-- Finally, PIVOT decades into columns so each row = (country, metric_name)
-- with decade values across. Limit to top 3 all-time medal countries.
-- =============================================================================
WITH step1 AS (
SELECT 
    n.noc
    ,n.country_name
    ,e.edition_year
    ,event_instance_id
    ,MAX(medal) as medal
FROM results r
INNER JOIN nocs n ON r.noc_id = n.noc
INNER JOIN editions e ON e.edition_id = r.edition_id
WHERE medal IS NOT NULL
GROUP BY n.noc,n.country_name,e.edition_year,event_instance_id)
,step2 as (SELECT 
    noc
    ,country_name
    ,LEFT(CAST(edition_year AS STRING),3)||'0' as decade
    ,medal
FROM step1)
,
step3 AS (
SELECT noc 
    ,country_name
    ,decade
    ,SUM(Gold) golds
    ,SUM(Silver) silvers
    ,SUM(Bronze) bronzes
    ,golds+silvers+bronzes as total_medals
FROM step2
PIVOT(
    COUNT(medal) FOR medal IN ('Gold' as Gold,'Silver' as Silver,'Bronze' as Bronze)
)
GROUP BY noc,country_name,decade)
,step4 AS (
SELECT noc
    ,country_name
    ,decade
    ,CAST(golds AS INTEGER) golds
    ,CAST(total_medals AS INTEGER) total_medals
FROM step3)
,step5 AS (
SELECT * FROM step4
UNPIVOT(
    measure_values FOR measure_names IN (golds,total_medals)
))
,step6 AS (
SELECT * FROM step5
PIVOT(
    SUM(measure_values) FOR decade IN ('1940','1950','1960','1970','1980','1990','2000','2010','2020','2030')
)
)
SELECT*FROM step6
;
-- =============================================================================
-- Q8 (Very Hard) - Moving average with window frame
-- For each Summer edition, calculate the 3-edition moving average of
-- total_participants (current + 2 preceding). Also show the difference
-- between actual participants and the moving average.
-- Tables: EDITIONS
-- Hint: ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
-- =============================================================================
SELECT 
    edition_id
    ,edition_year
    ,total_participants
    ,AVG(total_participants)OVER(ORDER BY edition_id ASC
    ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS moving_avg
    ,total_participants-moving_avg AS delta
FROM editions
WHERE season = 'Summer'
;
-- =============================================================================
-- Q9 (Very Hard) - MATCH_RECOGNIZE pattern (or equivalent with LAG)
-- Find countries that had a "medal surge" — 3 consecutive Summer editions
-- where their gold count strictly increased each time.
-- Show country, the 3 edition years, and the 3 gold counts.
-- Tables: RESULTS, EDITIONS, NOCS
-- Hint: LAG with 2 levels, or MATCH_RECOGNIZE if you're feeling bold.
-- =============================================================================
WITH step1 AS (
SELECT 
    r.noc_id
    ,event_instance_id
    ,edition_year
    ,MAX(medal) as medal
FROM results r
INNER JOIN editions e ON r.edition_id = e.edition_id
WHERE season = 'Summer' AND medal = 'Gold'
GROUP BY noc_id,event_instance_id,edition_year)
,step2 AS (
SELECT noc_id
    ,edition_year
    ,COUNT(medal) medal_counter
    ,LAG(medal_counter,1)OVER(PARTITION BY noc_id ORDER BY edition_year ASC) py_medal_counter
    ,LAG(medal_counter,2)OVER(PARTITION BY noc_id ORDER BY edition_year ASC) ppy_medal_counter
FROM step1
GROUP BY noc_id,edition_year)
SELECT 
    *
    ,CASE WHEN medal_counter > py_medal_counter AND ppy_medal_counter < py_medal_counter THEN 'SURGE' END as surge
FROM step2
WHERE surge = 'SURGE'
;
-- =============================================================================
-- Q10 (Tricky) - Self-join + window + PIVOT
-- For each edition, find the "closest rivalry" — the two countries with the
-- smallest difference in total medal count (minimum 10 medals each).
-- Show edition_year, country_1, country_2, medals_1, medals_2, and gap.
-- Then PIVOT to show the top rivalry per decade.
-- Tables: RESULTS, EDITIONS, NOCS
-- Hint: Self-join on edition, filter with inequality, use ROW_NUMBER.
-- =============================================================================
WITH step1 AS (
SELECT 
    noc_id
    ,MAX(medal) medal
    ,event_instance_id
    ,e.edition_id
    ,edition_year
FROM results r
INNER JOIN editions e ON r.edition_id =e.edition_id
WHERE medal IS NOT NULL
GROUP BY noc_id,event_instance_id ,e.edition_id,edition_year)
,step2 AS (
SELECT noc_id
    ,COUNT(medal) medal_counter
    ,edition_id
    ,edition_year
FROM step1
GROUP BY noc_id,edition_id,edition_year
HAVING medal_counter >= 10
ORDER BY edition_year DESC, medal_counter DESC)
,step3 AS (
SELECT 
    noc_id country1
    ,medal_counter medal1
    ,LAG(country1,1)OVER(PARTITION BY edition_id ORDER BY medal_counter DESC) country2
    ,LAG(medal1,1)OVER(PARTITION BY edition_id ORDER BY medal_counter DESC) medal2
    ,ABS(medal1-medal2) as delta
    ,edition_id
    ,edition_year
FROM step2)
,step4 AS (
SELECT *
    ,MIN(delta)OVER(PARTITION BY edition_id) mindelt
FROM step3)
SELECT 
    edition_id
    ,country1
    ,medal1
    ,country2
    ,medal2
    ,delta
FROM step4 
WHERE delta = mindelt
