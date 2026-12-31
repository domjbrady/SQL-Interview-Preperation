-- Practice queries exploring the Olympics schema
SELECT*FROM ATHLETES;
SELECT*FROM DISCIPLINES;
SELECT*FROM EDITIONS;
SELECT*FROM EVENTS;
SELECT*FROM NOCS;
SELECT*FROM RESULTS;
SELECT*FROM SPORT_GROUPS;

--1.	How many athletes in the database were born before 1900?
SELECT COUNT(DISTINCT ATHLETE_ID)
FROM ATHLETES
WHERE YEAR(DATE_OF_BIRTH)<1900
;
--2. List all Summer Olympic editions, showing the year, host city, and total participants — ordered by year.
SELECT EDITION_YEAR
    ,HOST_CITY
    ,TOTAL_PARTICIPANTS FROM EDITIONS
WHERE SEASON = 'Summer';

--3. Which disciplines are currently Olympic (i.e. DISCIPLINE_OLYMPIC_STATUS = TRUE)? How many are there?
SELECT DISCIPLINE_NAME FROM disciplines
WHERE DISCIPLINE_OLYMPIC_STATUS = TRUE;

--BASIC JOINS

--4.For each event, show the event name alongside its discipline name and sport group name. (Hint: EVENTS → DISCIPLINES → SPORT_GROUPS)
SELECT
    EVENT_NAME
    ,DISCIPLINE_NAME
    ,SPORTS_GROUP_NAME
FROM EVENTS e
INNER JOIN DISCIPLINES d
ON e.discipline_id = d.discipline_id
INNER JOIN sport_groups sg
ON d.sports_group_id = sg.sports_group_id
;
--5. How many athletes represented each country (NOC)? Show country name and count, top 10 only.
WITH STEP1 AS (
SELECT COUNT(DISTINCT a.athlete_id) as counter
    ,NOC_ID
FROM ATHLETES a 
INNER JOIN RESULTS r
ON a.athlete_id = r.athlete_id
GROUP BY NOC_ID
)
SELECT n.NOC, n.country_name,s1.counter FROM STEP1 s1
INNER JOIN NOCS n 
ON s1.NOC_ID = n.NOC
ORDER BY COUNTER DESC
LIMIT 10
;

--6. Which 5 countries have won the most Gold medals all-time? Show country name and gold count.

-- Per-athlete count (every individual gold medal awarded)
SELECT NOC_ID
    ,COUNTRY_NAME
    ,COUNT(ATHLETE_ID) Gold_Count
FROM RESULTS
INNER JOIN NOCS 
on NOCS.NOC = RESULTS.NOC_ID
WHERE MEDAL = 'Gold'
GROUP BY NOC_ID, COUNTRY_NAME
ORDER BY Gold_Count DESC
LIMIT 5;

-- Official medal table (one gold per event won, regardless of team size)
SELECT NOC_ID
    ,COUNTRY_NAME
    ,COUNT(DISTINCT EVENT_INSTANCE_ID) Gold_Count
FROM RESULTS
INNER JOIN NOCS 
on NOCS.NOC = RESULTS.NOC_ID
WHERE MEDAL = 'Gold'
GROUP BY NOC_ID, COUNTRY_NAME
ORDER BY Gold_Count DESC
LIMIT 5;

--7. For each Olympic edition (year + season), how many distinct disciplines were competed in? (Use RESULTS joined to EDITIONS and EVENTS → DISCIPLINES)
SELECT e.EDITION_YEAR
    ,e.SEASON
    ,e.HOST_CITY
    ,COUNT(DISTINCT d.discipline_name)
FROM EDITIONS e
INNER JOIN RESULTS r
ON e.edition_id=r.edition_id
INNER JOIN EVENTS ev
ON ev.event_id=r.event_id
INNER JOIN DISCIPLINES d
ON d.discipline_id = ev.discipline_id
GROUP BY e.edition_year, e.season,e.HOST_CITY
ORDER BY EDITION_YEAR DESC, SEASON DESC;

--8. Find athletes who have competed in both Summer and Winter Olympics. Show their name and the count of editions for each season.
WITH STEP1 as(
SELECT 
    COUNT(DISTINCT e.edition_id) as editioncount
    ,e.season
    ,r.athlete_id
FROM EDITIONS e
INNER JOIN RESULTS r
ON e.edition_id = r.edition_id
GROUP BY athlete_id,season)
,
STEP2 AS (
SELECT*FROM STEP1
PIVOT (
    SUM(editioncount)
    FOR SEASON in ('Winter','Summer')
)
WHERE "'Winter'" IS NOT NULL AND "'Summer'" IS NOT NULL
)
SELECT a.full_name
    ,"'Winter'" as Winter
    ,"'Summer'" as Summer
FROM STEP2 s2
INNER JOIN ATHLETES a
on s2.athlete_id = a.athlete_id
ORDER BY (Winter+Summer) DESC
;

--9. Which athlete has won medals across the most different disciplines? Show their name, the count of distinct disciplines, and list the discipline names
SELECT
    r.athlete_id
    ,a.full_name
    ,COUNT(r.medal)
    ,COUNT(DISTINCT d.discipline_name)
    ,LISTAGG(DISTINCT d.discipline_name, ', ') WITHIN GROUP (ORDER BY d.discipline_name) as DISCIPLINES
FROM RESULTS r
INNER JOIN EVENTS e
ON r.event_id = e.event_id
INNER JOIN disciplines d
on e.discipline_id = d.discipline_id
INNER JOIN ATHLETES a
on a.athlete_id = r.athlete_id
WHERE Medal IS NOT NULL
GROUP BY r.athlete_id,full_name
ORDER BY COUNT(DISTINCT d.discipline_name) DESC;

--10. Rank the top 10 countries by total medals at the 2020 Summer Olympics (EDITION_YEAR = 2020). Include Gold, Silver, and Bronze counts as separate columns.
WITH step1 AS (
SELECT 
    e.edition_id
    ,e.host_city
    ,e.edition_year
    ,e.season
    ,r.event_instance_id
    ,r.medal
    ,n.country_name
FROM editions e
INNER JOIN results r
ON e.edition_id=r.edition_id
INNER JOIN nocs n
ON n.noc=r.noc_id
WHERE e.season = 'Summer' 
    AND e.edition_year = 2020
    AND r.medal IS NOT NULL
),
step2 as (
SELECT 
    country_name
    ,medal
    ,COUNT(DISTINCT event_instance_id) as counter
FROM STEP1
GROUP BY medal, country_name)
,
step3 as (
SELECT * FROM step2
PIVOT (
    SUM(counter) FOR MEDAL IN ('Bronze','Silver','Gold')
))
SELECT country_name
    ,"'Gold'" as gold
    ,"'Silver'" as silver
    ,"'Bronze'" as bronze    
    ,(ZEROIFNULL(gold)+ZEROIFNULL(silver)+ZEROIFNULL(bronze)) as total_medals
FROM step3
ORDER BY total_medals DESC
LIMIT 5;

