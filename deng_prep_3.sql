-- Olympics schema pivot and table calculation practice questions
-- Co-authored with CoCo

-- ============================================================
-- QUESTION 1: PIVOT - Medal counts by season
-- Show each country's total Gold, Silver, and Bronze medals
-- pivoted into columns. Only include countries with 50+ total medals.
-- Tables: RESULTS, NOCS
-- ============================================================
WITH step1 AS (
SELECT 
    n.country_name
    ,r.noc_id
    //,event_instance_id
    ,MAX(r.medal) as medal
FROM results r
INNER JOIN nocs n ON r.noc_id = n.noc
WHERE medal IS NOT NULL
GROUP BY n.country_name,r.noc_id,event_instance_id
),
step2 as (
SELECT * FROM step1
PIVOT(COUNT(medal)
for medal IN ('Gold','Silver','Bronze')
))
SELECT *
    ,"'Gold'"+"'Silver'"+"'Bronze'" as total_medals
FROM step2
where total_medals >= 50
ORDER BY total_medals DESC
;

-- ============================================================
-- QUESTION 2: PIVOT - Top 5 sports by decade
-- Pivot the number of events held per decade (columns) for
-- each sport group. Decades: 1900s, 1920s, 1940s, 1960s, 1980s, 2000s, 2020s
-- Tables: RESULTS, EVENTS, DISCIPLINES, SPORT_GROUPS, EDITIONS
-- ============================================================

WITH step1 AS (
SELECT 
    left(e.edition_year,3)||'0' as decade
    ,event_id
FROM results r 
INNER JOIN editions e ON r.edition_id = e.edition_id
GROUP BY edition_year, event_id

)
, step2 as (
SELECT 
    decade
    ,s1.event_id
    ,s.sports_group_name
FROM step1 s1
INNER JOIN events e ON e.event_id = s1.event_id
INNER JOIN disciplines d on d.discipline_id = e.discipline_id
INNER JOIN sport_groups s on s.sports_group_id = d.sports_group_id
)
SELECT * FROM step2
PIVOT(
    COUNT(event_id) for decade in ('1900','1920','1940','1960','1980','2000','2020')
)

;

-- ============================================================
-- QUESTION 3: PIVOT - Host city medal distribution
-- For each host city, pivot the count of Gold medals won by
-- the top 3 NOCs (USA, GBR, GER) into separate columns.
-- Tables: RESULTS, EDITIONS, NOCS
-- ============================================================
WITH step1 AS (
SELECT 
    e.host_city
    ,r.noc_id
    ,MAX(medal) as gold_medals
FROM results r
INNER JOIN editions e on r.edition_id = e.edition_id
WHERE medal = 'Gold' AND (r.noc_id = 'USA' OR r.noc_id = 'GBR' OR r.noc_id = 'GER')
GROUP BY event_instance_id,e.host_city,r.noc_id)
SELECT * FROM step1
PIVOT (
    COUNT(gold_medals) FOR noc_id IN ('USA','GBR','GER')
)

;

-- ============================================================
-- QUESTION 4: TABLE CALC - Running total of medals by country
-- For USA, show a running total of Gold medals across editions
-- ordered by year. Include columns: year, golds_that_year, running_total.
-- Tables: RESULTS, EDITIONS
-- ============================================================

WITH step1 AS (
SELECT 
    r.noc_id as country
    ,MAX(r.medal) as goldmedal
    ,r.event_instance_id eventinstance
    ,e.edition_year
FROM results r
INNER JOIN editions e ON r.edition_id = e.edition_id
WHERE noc_id = 'USA' AND medal = 'Gold'
GROUP BY r.noc_id,e.edition_year,r.event_instance_id)
,step2 AS (
SELECT 
    country
    ,count(goldmedal) as goldcount
    ,edition_year
FROM step1
GROUP BY country, edition_year)

SELECT *
    ,SUM(goldcount) OVER (ORDER BY edition_year ASC)
FROM step2
ORDER BY edition_year DESC;



-- ============================================================
-- QUESTION 5: TABLE CALC - Rank countries by medal count per edition
-- For the 2020 Summer Olympics (edition_year = 2020, season = 'Summer'),
-- rank countries by total medal count. Include dense rank.
-- Tables: RESULTS, EDITIONS, NOCS
-- ============================================================

SELECT 
    r.noc_id
    ,COUNT(DISTINCT event_instance_id) as medal_count
    ,DENSE_RANK() OVER(ORDER BY medal_count DESC) country_rank
FROM results r 
INNER JOIN editions e ON r.edition_id = e.edition_id
WHERE r.medal IS NOT NULL AND e.edition_year = 2020 AND e.season = 'Summer'
GROUP BY r.noc_id
;


-- ============================================================
-- QUESTION 6: TABLE CALC - Year-over-year change in participation
-- Calculate the year-over-year change (difference and % change)
-- in total_participants for Summer Olympics editions.
-- Use LAG to reference the prior edition.
-- Tables: EDITIONS
-- ============================================================

WITH step1 AS (
SELECT 
    edition_year
    ,total_participants
    ,LAG(total_participants,1) OVER(ORDER BY edition_year ASC) as py_participants
FROM editions
WHERE season = 'Summer')
SELECT * 
    ,total_participants-py_participants as difference
   ,(difference/py_participants)*100 as percent_change
FROM step1

-- ============================================================
-- QUESTION 7: PIVOT + TABLE CALC combo
-- Pivot Gold/Silver/Bronze counts per edition year for GBR,
-- then add a running total column for all medals combined
-- across years. Limit to Summer games from 2000 onward.
-- Tables: RESULTS, EDITIONS
-- ============================================================
;
WITH medal_per_event AS (
SELECT 
    r.noc_id
    ,edition_year
    ,MAX(r.medal) as medal
    ,r.event_instance_id
FROM results r
INNER JOIN editions e ON r.edition_id = e.edition_id
WHERE r.medal IS NOT NULL AND r.noc_id = 'GBR' AND season = 'Summer' AND edition_year >= 2000
GROUP BY noc_id,edition_year,event_instance_id
)
,step2 as (
SELECT *
FROM medal_per_event
PIVOT(
    COUNT(medal) FOR medal IN ('Gold','Silver','Bronze')
))
SELECT
    noc_id
    ,edition_year
    ,SUM("'Gold'") as Gold
    ,SUM("'Silver'") as Silver
    ,SUM("'Bronze'") as Bronze
    ,Gold + Silver + Bronze as total_medals
    ,SUM(total_medals)OVER(ORDER BY edition_year ASC) as medal_running_total
FROM step2
GROUP BY noc_id,edition_year
ORDER BY edition_year DESC;

-- ============================================================
-- QUESTION 8: TABLE CALC - Moving average of country medal counts
-- Calculate a 3-edition moving average of total medals won by
-- Australia (AUS) in Summer Olympics, ordered by year.
-- Tables: RESULTS, EDITIONS
-- ============================================================
WITH step1 AS (
SELECT 
    r.noc_id
    ,r.event_instance_id
    ,e.edition_year
    ,MAX(medal) medal
FROM results r 
INNER JOIN editions e on r.edition_id = e.edition_id
WHERE r.noc_id = 'AUS' and medal IS NOT NULL and season = 'Summer'
GROUP BY r.noc_id,r.event_instance_id,e.edition_year)
,step2 AS (
SELECT
    noc_id
    ,edition_year
    ,COUNT(medal) medal_count
    ,ROUND(AVG(medal_count) OVER(
        ORDER BY edition_year ASC
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ),1) as rolling_avg_3_edition
FROM step1
GROUP BY edition_year,noc_id
ORDER BY edition_year DESC
)
SELECT * FROM step2




-- ============================================================
-- QUESTION 9: PIVOT - Male vs Female athlete counts by discipline
-- Pivot athlete sex (M/F) into columns showing the count of
-- distinct athletes per discipline. Only include disciplines
-- with 500+ total athletes.
-- Tables: RESULTS, ATHLETES, EVENTS, DISCIPLINES
-- ============================================================




-- ============================================================
-- QUESTION 10: TABLE CALC - Percent of total and cumulative percent
-- For Summer 2012 (edition_year=2012), show each country's medal count,
-- percent of all medals awarded, and cumulative percent
-- (ordered by medal count descending). Top 20 only.
-- Tables: RESULTS, EDITIONS, NOCS
-- ============================================================


