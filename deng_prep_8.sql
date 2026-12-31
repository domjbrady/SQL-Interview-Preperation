--1.	How many athletes in the database were born before 1900?
SELECT 
    COUNT(DISTINCT athlete_id)
FROM athletes
WHERE YEAR(date_of_birth) <1900
;

--2. List all Summer Olympic editions, showing the year, host city, and total participants — ordered by year.
SELECT  
    edition_id
    ,edition_year
    ,host_city
    ,total_participants
FROM editions e
WHERE season = 'Summer'
ORDER BY edition_year DESC
;
--3. Which disciplines are currently Olympic (i.e. DISCIPLINE_OLYMPIC_STATUS = TRUE)? How many are there?
SELECT 
    discipline_id
    ,discipline_name
    ,COUNT(discipline_id)OVER() as total_disciplines_in_olympics

FROM disciplines
WHERE discipline_olympic_status = TRUE
;

--4.For each event, show the event name alongside its discipline name and sport group name. (Hint: EVENTS → DISCIPLINES → SPORT_GROUPS)
SELECT 
    e.event_name
    ,d.discipline_name
    ,sg.sports_group_name
    
FROM events e 
INNER JOIN disciplines d ON e.discipline_id = d.discipline_id
INNER JOIN sport_groups sg ON sg.sports_group_id = d.sports_group_id
;
--5. How many athletes represented each country (NOC)? Show country name and count, top 10 only.

SELECT 
    noc_id
    ,country_name
    ,COUNT(DISTINCT athlete_id) athlete_counter
FROM results r
INNER JOIN nocs n ON r.noc_id = n.noc
GROUP BY noc_id, country_name
;
--6. Which 5 countries have won the most Gold medals all-time? Show country name and gold count.
-- Per-athlete count (every individual gold medal awarded)
SELECT 
    r.noc_id
    ,n.country_name
    ,COUNT(medal) as gold_count
FROM results r
INNER JOIN nocs n ON n.noc = r.noc_id
WHERE medal = 'Gold'
GROUP BY noc_id,country_name
ORDER BY gold_count DESC
LIMIT 5;

-- Official medal table (one gold per event won, regardless of team size)
WITH step1 AS (
SELECT 
    r.noc_id
    ,n.country_name
    ,event_instance_id
    ,MAX(medal) medal
FROM results r
INNER JOIN nocs n ON n.noc = r.noc_id
WHERE medal = 'Gold'
GROUP BY r.noc_id,n.country_name,event_instance_id)
SELECT 
    noc_id
    ,country_name
    ,COUNT(medal) as gold_count
FROM step1
GROUP BY noc_id,country_name
ORDER BY gold_count DESC
LIMIT 5;

--7. For each Olympic edition (year + season), how many distinct disciplines were competed in? (Use RESULTS joined to EDITIONS and EVENTS → DISCIPLINES)
SELECT 
    e.edition_id
    ,e.edition_year
    ,e.season
    ,COUNT(DISTINCT d.discipline_id) distinct_disciplines
FROM editions e
INNER JOIN results r ON r.edition_id = e.edition_id
INNER JOIN events ev ON ev.event_id = r.event_id
INNER JOIN disciplines d on d.discipline_id = ev.discipline_id
GROUP BY e.edition_id,e.edition_year,e.season
ORDER BY edition_year DESC, season ASC;

--8. Find athletes who have competed in both Summer and Winter Olympics. Show their name and the count of editions for each season.
WITH step1 AS (
SELECT 
    athlete_id
    ,season
    ,r.edition_id
FROM results r
INNER JOIN editions e on r.edition_id = e.edition_id)
,step2 AS (SELECT * FROM step1
PIVOT (
    COUNT(edition_id) FOR season IN ('Summer' summer,'Winter' winter)
))
SELECT 
    full_name
    ,a.athlete_id
    ,summer
    ,winter
    ,summer+winter total
FROM step2
INNER JOIN athletes a ON a.athlete_id = step2.athlete_id
WHERE summer>0 AND winter >0
ORDER BY total DESC
;
--9. Which athlete has won medals across the most different disciplines? Show their name, the count of distinct disciplines, and list the discipline names
SELECT 
    a.athlete_id
    ,full_name
    ,COUNT(DISTINCT d.discipline_id) discipline_count
FROM results r
INNER JOIN events e ON e.event_id = r.event_id
INNER JOIN disciplines d ON d.discipline_id = e.discipline_id
INNER JOIN athletes a ON a.athlete_id = r.athlete_id
WHERE medal IS NOT NULL
GROUP BY a.athlete_id,full_name
ORDER BY discipline_count DESC
;
--10. Rank the top 10 countries by total medals at the 2020 Summer Olympics (EDITION_YEAR = 2020). Include Gold, Silver, and Bronze counts as separate columns.
WITH step1 AS (
SELECT 
    noc_id
    ,medal
FROM results r
INNER JOIN editions e ON r.edition_id = e.edition_id
WHERE edition_year = 2020 AND season = 'Summer' AND medal IS NOT NULL)
SELECT  
    gold+silver+bronze as total_medals
    ,*
FROM step1
PIVOT(
    COUNT(medal) FOR medal IN ('Gold' gold,'Silver' silver,'Bronze' bronze)
)
ORDER BY total_medals DESC
LIMIT 10
;
