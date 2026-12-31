-- 10 intermediate/advanced Olympics questions: pivots, unpivots, table calcs, window frames

-- =============================================================================
-- Q1 (Medium) - UNPIVOT + EDITIONS
-- The EDITIONS table has TOTAL_MEDALS, TOTAL_DISCIPLINES, TOTAL_PARTICIPANTS,
-- and TOTAL_COUNTRIES as separate columns. UNPIVOT these four metrics into rows
-- (metric_name, metric_value) for Summer editions only.
-- Order by edition_year, metric_name.
-- Tables: EDITIONS
-- =============================================================================
SELECT 
    edition_id
    ,edition_year
    ,host_city
    ,measure_names
    ,measure_values
FROM editions e
UNPIVOT(
    measure_values FOR measure_names IN (total_medals,total_disciplines,total_participants,total_countries)
)
WHERE season = 'Summer'
ORDER BY edition_year DESC, measure_names DESC
;

-- =============================================================================
-- Q2 (Medium) - PIVOT medal counts by season
-- Pivot the RESULTS table to show each country (NOC_ID) with total medals
-- split into two columns: Summer_Medals and Winter_Medals.
-- Only include countries with 50+ total medals across both seasons.
-- =============================================================================
WITH step1 AS (
SELECT 
    season
    ,noc_id
    ,medal  
FROM results r
INNER JOIN editions e on e.edition_id = r.edition_id
WHERE medal IS NOT NULL
--GR
)
,step2 AS (
SELECT *
    ,gold+bronze+silver as total_medals
FROM step1
PIVOT(
    COUNT(medal) FOR medal IN ('Gold' gold,'Bronze' bronze,'Silver' silver)
))
,step3 AS (
SELECT
    season
    ,noc_id
    ,total_medals
FROM step2
)
,step4 AS (
SELECT * FROM step3
PIVOT(
    SUM(total_medals) FOR season IN ('Summer' summer,'Winter' winter)
))
SELECT * FROM step4
WHERE summer+winter >=50
;
-- =============================================================================
-- Q3 (Medium) - PERCENT_RANK + RESULTS
-- For each athlete, calculate their total medal count and assign a PERCENT_RANK
-- within their country (NOC_ID). Show athlete_id, noc_id, medal_count,
-- and pct_rank. Only include athletes with 3+ medals.
-- =============================================================================
WITH step1 AS (
SELECT 
    athlete_id
    ,noc_id
    ,COUNT(medal) AS medal_count
FROM results 
WHERE medal IS NOT NULL
GROUP BY athlete_id, noc_id
HAVING medal_count >=3
ORDER BY medal_count DESC)
SELECT * 
    ,ROUND(PERCENT_RANK()OVER(ORDER BY medal_count ASC),3) as perc_rank
FROM step1
ORDER BY medal_count DESC
;

-- =============================================================================
-- Q4 (Medium-Hard) - Running total with window frame
-- For each Summer edition (ordered by year), show the edition_year,
-- total_participants, a cumulative sum of total_participants across all
-- prior editions (inclusive), and what percentage the current edition's
-- participants represent of that running total.
-- =============================================================================
WITH step1 AS (
SELECT 
    edition_id
    ,edition_year
    ,total_participants
FROM editions
WHERE season = 'Summer'
ORDER BY edition_year ASC)
SELECT * 
    ,SUM(total_participants) OVER(ORDER BY edition_year ASC) as running_sum
    ,ROUND((total_participants/running_sum)*100,2) as perc_of_running
FROM step1
;

-- =============================================================================
-- Q5 (Hard) - UNPIVOT + conditional aggregation
-- UNPIVOT the EDITIONS columns TOTAL_MEDALS and TOTAL_PARTICIPANTS into rows.
-- Then calculate, per season, the average value for each metric.
-- Final output: season, metric_name, avg_value.
-- =============================================================================
WITH step1 AS (
SELECT 
    edition_id
    ,season
    ,total_medals
    ,total_participants
FROM editions)
,step2 AS (
SELECT * FROM step1
UNPIVOT(
    measure_values FOR measure_names IN (total_medals,total_participants)
))
SELECT 
    season
    ,measure_names
    ,ROUND(AVG(measure_values),0) avg_measure_values
FROM step2
GROUP BY season,measure_names
;

-- =============================================================================
-- Q6 (Hard) - PIVOT + NTILE quartiles
-- Assign each country to a quartile (NTILE(4)) based on their all-time medal
-- count. Then PIVOT to show how many countries fall into each quartile,
-- broken out by whether they have won at least one Gold (has_gold = TRUE/FALSE).
-- =============================================================================
WITH step1 AS (
SELECT 
    noc_id
    ,event_instance_id
    ,MAX(medal) medal
FROM results r
WHERE medal IS NOT NULL
GROUP BY noc_id,event_instance_id)
,step2 AS (SELECT 
    noc_id
    ,medal
    ,COUNT(medal) OVER(PARTITION BY noc_id) all_time
FROM step1)
,step3 AS (
SELECT 
    noc_id
    ,all_time
    ,NTILE(4)OVER(ORDER BY all_time) as quart
FROM step2
GROUP BY noc_id,all_time)
,step4 AS (SELECT 
    step2.noc_id
    ,step2.all_time
    ,quart
    ,medal
FROM step3
INNER JOIN step2 ON step2.noc_id = step3.noc_id)
SELECT *
    ,CASE WHEN gold > 0 THEN TRUE ELSE FALSE END as has_won_gold
FROM step4
PIVOT(
    COUNT(medal) FOR medal IN ('Gold' gold,'Silver' silver,'Bronze' bronze)
)
;

-- =============================================================================
-- Q7 (Hard) - LAG/LEAD + edition-over-edition growth
-- For each Summer edition, calculate the total number of competing countries.
-- Show edition_year, total_countries, the previous edition's total_countries,
-- the absolute change, and the percentage growth from the prior edition.
-- Flag any edition where growth exceeded 20% as 'EXPANSION'.
-- =============================================================================
SELECT 
    edition_id
    ,edition_year
    ,total_countries
    ,LAG(total_countries,1)OVER(ORDER BY edition_year) as py_countries
    ,total_countries-py_countries as delta
    ,delta/total_countries as perc_growth
    ,CASE WHEN perc_growth >= 0.2 THEN 'EXPANSION' END as growth_flag
FROM editions
WHERE season = 'Summer'
ORDER BY edition_year DESC
;

-- =============================================================================
-- Q8 (Very Hard) - PIVOT multiple aggregations
-- For each sport group, pivot the SEASON column (Summer/Winter) to show:
-- summer_discipline_count, winter_discipline_count, summer_olympic_count,
-- winter_olympic_count. Use conditional aggregation inside the pivot or
-- multiple CTEs. Include only sport groups that have disciplines in BOTH seasons.
-- =============================================================================
WITH step1 AS (
SELECT 
    sg.sports_group_id
    ,sg.sports_group_name
    ,season
    ,discipline_olympic_status
    ,COUNT(DISTINCT discipline_id) discipline_count
FROM sport_groups sg
INNER JOIN disciplines d ON d.sports_group_id = sg.sports_group_id
GROUP BY sg.sports_group_id,sports_group_name,season,discipline_olympic_status)
,step2 AS (
SELECT 
    sports_group_id
    ,sports_group_name
    ,season||'-'||discipline_olympic_status as cat
    ,discipline_count
FROM step1)
SELECT * FROM step2
PIVOT(
    SUM(discipline_count) for cat IN ('Summer-true','Summer-false','Winter-true','Winter-false')
)
;
-- =============================================================================
-- Q9 (Very Hard) - UNPIVOT + PIVOT combo with window calc
-- Start with EDITIONS. UNPIVOT total_medals and total_participants into rows.
-- Then compute a 3-edition moving average (per metric, per season) using
-- ROWS BETWEEN 2 PRECEDING AND CURRENT ROW. Finally, PIVOT the metric_name
-- back into columns so the output has: season, edition_year,
-- moving_avg_medals, moving_avg_participants.
-- =============================================================================
WITH step1 AS (
SELECT 
    edition_year
    ,season
    ,AVG(total_medals)OVER(PARTITION BY season ORDER BY edition_year ASC ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) medals_moving_avg
    ,AVG(total_participants)OVER(PARTITION BY season ORDER BY edition_year ASC ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) participants_moving_avg
FROM editions e)
,step2 AS (SELECT * FROM step1
UNPIVOT(
    measure_values FOR measure_names IN (medals_moving_avg,participants_moving_avg)
))
SELECT * FROM step2
;
-- =============================================================================
-- Q10 (Very Hard) - MATCH_RECOGNIZE or equivalent
-- Find editions where total_participants dipped (decreased from the prior
-- edition) and then immediately recovered (increased in the next edition).
-- Show the "valley" edition_year, the prior year's participants, the valley
-- participants, and the recovery year's participants. Use LAG and LEAD
-- (or MATCH_RECOGNIZE). Filter to Summer editions only.
-- =============================================================================
WITH step1 AS (
SELECT
    edition_id
    ,edition_year
    ,LAG(total_participants,1)OVER(ORDER BY edition_year ASC) prev_participants
    ,total_participants
    ,LEAD(total_participants,1)OVER(ORDER BY edition_year ASC) post_participants
FROM editions
WHERE season = 'Summer'
ORDER BY edition_year ASC)
SELECT * 
    ,CASE WHEN total_participants < prev_participants AND total_participants < post_participants THEN TRUE ELSE FALSE END as ValleyFLag
FROM step1

