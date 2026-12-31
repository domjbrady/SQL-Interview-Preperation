-- 10 increasingly tricky Olympics schema questions
-- Co-authored with CoCo

-- =============================================================================
-- Q1 (Easy) - SPORT_GROUPS
-- Which sport groups are associated with the Summer season?
-- =============================================================================
SELECT 
    sports_group_id
   ,sports_group_name 
FROM sport_groups
WHERE season = 'Summer'
;
-- =============================================================================
-- Q2 (Easy) - EDITIONS
-- List all Olympic editions hosted in London, ordered by year.
-- Show edition_year, season, host_city, and total_participants.
-- =============================================================================
SELECT 
    edition_year
    ,season
    ,host_city
    ,total_participants
FROM editions
WHERE host_city = 'London, Great Britain' 
ORDER BY edition_year DESC
;
-- =============================================================================
-- Q3 (Easy-Medium) - NOCS
-- Which countries have competed in the modern Olympics but have a historical era?
-- =============================================================================
SELECT * FROM nocs n
WHERE competed_in_modern_olympics = TRUE AND country_era <> 'Modern Countries'
;
-- =============================================================================
-- Q4 (Medium) - DISCIPLINES + SPORT_GROUPS
-- List all currently Olympic disciplines alongside their sport group name and season.
-- =============================================================================
SELECT 
    d.discipline_id
    ,d.discipline_name
    ,sg.sports_group_name
    ,sg.season
    
FROM disciplines d
INNER JOIN sport_groups sg ON d.sports_group_id = sg.sports_group_id
WHERE discipline_olympic_status = TRUE
;
-- =============================================================================
-- Q5 (Medium) - RESULTS + ATHLETES
-- Find the top 10 athletes by total gold medals won (solo events only).
-- Show their name, sex, and gold medal count.
-- =============================================================================
SELECT 
    a.full_name
    ,a.sex
    ,r.athlete_id
    ,COUNT(r.medal) as gold_count
FROM results r
INNER JOIN athletes a ON r.athlete_id = a.athlete_id
WHERE team_or_solo = 'Solo' AND medal = 'Gold'
GROUP BY a.full_name,a.sex,r.athlete_id
ORDER BY gold_count DESC
LIMIT 10
;
-- =============================================================================
-- Q6 (Medium-Hard) - RESULTS + EVENTS + DISCIPLINES
-- Which discontinued events still had medals awarded, and in which discipline?
-- Return distinct event/discipline pairs.
-- =============================================================================
WITH step1 AS (
SELECT 
    e.event_name
    ,d.discipline_name
    ,e.is_event_discontinued
    ,COUNT(medal) medal_count
FROM events e
INNER JOIN disciplines d ON e. discipline_id = d.discipline_id
INNER JOIN results r ON r.event_id = e.event_id
WHERE is_event_discontinued = True 
GROUP BY e.event_name, d.discipline_name,e.is_event_discontinued
HAVING medal_count >0
ORDER BY medal_count DESC)

SELECT event_name
    ,discipline_name
FROM step1;

-- =============================================================================
-- Q7 (Hard) - RESULTS + EDITIONS + NOCS
-- Rank countries by medal count in the 21st century (editions from 2000+).
-- Show top 15 with gold/silver/bronze breakdown and total.
-- =============================================================================
WITH step1 AS (
SELECT 
    r.noc_id
    ,n.country_name
    ,r.event_instance_id
    ,MAX(r.medal) as medal
FROM results r
INNER JOIN editions e ON e.edition_id = r.edition_id
INNER JOIN nocs n on n.noc = r.noc_id
WHERE e.edition_year>=2000 AND medal IS NOT NULL
GROUP BY r.event_instance_id,r.noc_id,n.country_name)
SELECT 
    noc_id
    ,country_name
    ,COUNT(medal) as Total_Medals
    ,SUM(CASE medal WHEN 'Gold' THEN 1 ELSE 0 END) as Gold_Count
    ,SUM(CASE medal WHEN 'Silver' THEN 1 ELSE 0 END) as Silver_Count
    ,SUM(CASE medal WHEN 'Bronze' THEN 1 ELSE 0 END) as Bronze_Count
FROM step1
GROUP BY noc_id,country_name
ORDER BY Total_Medals DESC
LIMIT 15
;

-- =============================================================================
-- Q8 (Hard) - ATHLETES + RESULTS + EDITIONS
-- Find athletes who competed in Olympics spanning 20+ years between their
-- first and last appearance. Show their name, first/last year, span, and
-- number of distinct editions attended.
-- =============================================================================

SELECT 
    a.athlete_id
    ,full_name
    ,MIN(edition_year) as first_year
    ,MAX(edition_year) as last_year
    ,last_year-first_year as span
    ,COUNT(DISTINCT e.edition_id) as e_count
FROM editions e
INNER JOIN results r ON r.edition_id = e.edition_id
INNER JOIN athletes a ON a.athlete_id = r.athlete_id
GROUP BY a.athlete_id,full_name
HAVING span >=20
ORDER BY span DESC;

-- =============================================================================
-- Q9 (Very Hard) - ALL TABLES: RESULTS + ATHLETES + EVENTS + DISCIPLINES +
--                  SPORT_GROUPS + EDITIONS + NOCS
-- For each sport group, find the country that has won the most gold medals
-- across all editions. Return one row per sport group with the top country.
-- =============================================================================
WITH step1 AS (
SELECT 
    sg.sports_group_name
    ,n.noc
    ,n.country_name
    ,COUNT(*) gold_count
FROM sport_groups sg
INNER JOIN disciplines d ON sg.sports_group_id = d.sports_group_id
INNER JOIN events e ON e.discipline_id = d.discipline_id
INNER JOIN results r ON r.event_id = e.event_id
INNER JOIN editions ed ON ed.edition_id = r.edition_id
INNER JOIN athletes a ON a.athlete_id = r.athlete_id
INNER JOIN nocs n ON n.noc = r.noc_id
WHERE r.medal = 'Gold'
GROUP BY sg.sports_group_name, n.noc, n.country_name
)
SELECT *
    ,RANK() OVER(PARTITION BY sports_group_name ORDER BY gold_count DESC) as ranked
FROM step1
QUALIFY ranked = 1;

-- =============================================================================
-- Q10 (Tricky) - RESULTS + ATHLETES + EDITIONS + NOCS + EVENTS + DISCIPLINES
-- Find athletes who won medals for different countries (NOCs) across editions.
-- This catches cases of nationality changes, country dissolutions, etc.
-- Show the athlete name, number of countries, and a comma-separated list.
-- =============================================================================
WITH step1 AS (
SELECT 
    a.athlete_id
    ,full_name
    ,n.noc
    ,n.country_name
    ,medal
    ,e.edition_id
FROM results r
INNER JOIN athletes a ON a.athlete_id = r.athlete_id
INNER JOIN editions e ON e.edition_id = r.edition_id
INNER JOIN nocs n ON n.noc = r.noc_id
WHERE medal IS NOT NULL
),
multiples as (
SELECT 
    athlete_id
    ,COUNT(DISTINCT noc) country_count
FROM step1
GROUP BY athlete_id
HAVING country_count>1)

SELECT multiples.athlete_id
    ,full_name
    ,MAX(country_count)
    ,LISTAGG(DISTINCT country_name,',')
FROM multiples
LEFT JOIN step1 ON multiples.athlete_id = step1.athlete_ID
GROUP BY multiples.athlete_id,full_name
