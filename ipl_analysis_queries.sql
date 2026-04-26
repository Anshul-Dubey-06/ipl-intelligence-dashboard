-- ============================================================
--  PROJECT 3: IPL Player & Team Intelligence
--  Database: ipl_analysis
--  Tables: matches, deliveries
-- ============================================================

USE ipl_analysis;

-- ────────────────────────────────────────────────────────────
--  STEP 1: CREATE BATTING STATS VIEW
--  This calculates raw batting metrics for every player
-- ────────────────────────────────────────────────────────────
CREATE OR REPLACE VIEW batting_stats AS
SELECT 
    batter AS player,
    COUNT(DISTINCT match_id)                                    AS matches,
    SUM(batsman_runs)                                           AS total_runs,
    COUNT(CASE WHEN is_wide = 0 THEN 1 END)                    AS balls_faced,
    ROUND(SUM(batsman_runs) / COUNT(CASE WHEN is_wide=0 THEN 1 END) * 100, 2) AS strike_rate,
    SUM(is_four)                                                AS fours,
    SUM(is_six)                                                 AS sixes,
    ROUND(SUM(is_four + is_six) / COUNT(CASE WHEN is_wide=0 THEN 1 END) * 100, 2) AS boundary_pct
FROM deliveries
GROUP BY batter
HAVING matches >= 20
   AND balls_faced >= 200;


-- ────────────────────────────────────────────────────────────
--  STEP 2: CREATE BOWLING STATS VIEW
-- ────────────────────────────────────────────────────────────
CREATE OR REPLACE VIEW bowling_stats AS
SELECT 
    bowler AS player,
    COUNT(DISTINCT match_id)                                         AS matches,
    COUNT(CASE WHEN is_wide = 0 AND is_noball = 0 THEN 1 END)       AS balls_bowled,
    SUM(total_runs)                                                  AS runs_conceded,
    SUM(is_wicket)                                                   AS wickets,
    ROUND(COUNT(CASE WHEN is_wide=0 AND is_noball=0 THEN 1 END)/6, 2) AS overs,
    ROUND(SUM(total_runs) / 
          (COUNT(CASE WHEN is_wide=0 AND is_noball=0 THEN 1 END)/6), 2) AS economy,
    ROUND(COUNT(CASE WHEN is_wide=0 AND is_noball=0 THEN 1 END) / 
          NULLIF(SUM(is_wicket), 0), 2)                              AS bowling_sr
FROM deliveries
GROUP BY bowler
HAVING matches >= 20
   AND balls_bowled >= 200;


-- ────────────────────────────────────────────────────────────
--  Q1: TOP 20 BATTERS BY TOTAL RUNS
-- ────────────────────────────────────────────────────────────
SELECT 
    player,
    matches,
    total_runs,
    balls_faced,
    strike_rate,
    fours,
    sixes,
    boundary_pct
FROM batting_stats
ORDER BY total_runs DESC
LIMIT 20;


-- ────────────────────────────────────────────────────────────
--  Q2: TOP 20 BOWLERS BY WICKETS
-- ────────────────────────────────────────────────────────────
SELECT 
    player,
    matches,
    wickets,
    runs_conceded,
    overs,
    economy,
    bowling_sr
FROM bowling_stats
ORDER BY wickets DESC
LIMIT 20;


-- ────────────────────────────────────────────────────────────
--  Q3: MVP BATTING SCORE
--  Composite score combining runs, strike rate, boundary %
--  Each metric normalized to 0-100 scale
--  CONCEPT: We use (value - min) / (max - min) * 100
-- ────────────────────────────────────────────────────────────
CREATE OR REPLACE VIEW batting_mvp AS
WITH stats AS (SELECT * FROM batting_stats),
ranges AS (
    SELECT 
        MIN(total_runs)    AS min_runs,   MAX(total_runs)    AS max_runs,
        MIN(strike_rate)   AS min_sr,     MAX(strike_rate)   AS max_sr,
        MIN(boundary_pct)  AS min_bp,     MAX(boundary_pct)  AS max_bp
    FROM stats
)
SELECT 
    s.player,
    s.matches,
    s.total_runs,
    s.strike_rate,
    s.boundary_pct,
    -- Normalize each metric to 0-100
    ROUND((s.total_runs   - r.min_runs) / (r.max_runs - r.min_runs) * 100, 2) AS norm_runs,
    ROUND((s.strike_rate  - r.min_sr)   / (r.max_sr   - r.min_sr)  * 100, 2) AS norm_sr,
    ROUND((s.boundary_pct - r.min_bp)   / (r.max_bp   - r.min_bp)  * 100, 2) AS norm_boundary,
    -- Composite batting score (weighted)
    ROUND(
        ((s.total_runs   - r.min_runs) / (r.max_runs - r.min_runs) * 100) * 0.40 +
        ((s.strike_rate  - r.min_sr)   / (r.max_sr   - r.min_sr)  * 100) * 0.35 +
        ((s.boundary_pct - r.min_bp)   / (r.max_bp   - r.min_bp)  * 100) * 0.25
    , 2) AS batting_score
FROM stats s
CROSS JOIN ranges r;


-- ────────────────────────────────────────────────────────────
--  Q4: MVP BOWLING SCORE
-- ────────────────────────────────────────────────────────────
CREATE OR REPLACE VIEW bowling_mvp AS
WITH stats AS (SELECT * FROM bowling_stats),
ranges AS (
    SELECT 
        MIN(wickets)    AS min_w,   MAX(wickets)    AS max_w,
        MIN(economy)    AS min_eco,  MAX(economy)    AS max_eco,
        MIN(bowling_sr) AS min_bsr,  MAX(bowling_sr) AS max_bsr
    FROM stats
)
SELECT 
    s.player,
    s.matches,
    s.wickets,
    s.economy,
    s.bowling_sr,
    -- Normalize — for economy and bowling_sr LOWER is better
    ROUND((s.wickets    - r.min_w)   / (r.max_w   - r.min_w)   * 100, 2) AS norm_wickets,
    ROUND(100 - (s.economy   - r.min_eco) / (r.max_eco - r.min_eco) * 100, 2) AS norm_economy,
    ROUND(100 - (s.bowling_sr - r.min_bsr)/ (r.max_bsr - r.min_bsr)* 100, 2) AS norm_bowling_sr,
    -- Composite bowling score
    ROUND(
        ((s.wickets    - r.min_w)   / (r.max_w   - r.min_w)   * 100) * 0.40 +
        (100 - (s.economy   - r.min_eco) / (r.max_eco - r.min_eco) * 100) * 0.35 +
        (100 - (s.bowling_sr - r.min_bsr)/ (r.max_bsr - r.min_bsr)* 100) * 0.25
    , 2) AS bowling_score
FROM stats s
CROSS JOIN ranges r;


-- ────────────────────────────────────────────────────────────
--  Q5: FINAL MVP SCORE — combining batting + bowling
-- ────────────────────────────────────────────────────────────
SELECT 
    COALESCE(b.player, bw.player)   AS player,
    COALESCE(b.batting_score, 0)    AS batting_score,
    COALESCE(bw.bowling_score, 0)   AS bowling_score,
    -- All-rounder gets 60/40 split, pure player gets 100%
    ROUND(
        CASE 
            WHEN b.player IS NOT NULL AND bw.player IS NOT NULL 
                THEN b.batting_score * 0.6 + bw.bowling_score * 0.4
            WHEN b.player IS NOT NULL 
                THEN b.batting_score
            ELSE bw.bowling_score
        END
    , 2) AS mvp_score,
    CASE 
        WHEN b.player IS NOT NULL AND bw.player IS NOT NULL THEN 'All-rounder'
        WHEN b.player IS NOT NULL THEN 'Batter'
        ELSE 'Bowler'
    END AS player_type,
    b.total_runs,
    b.strike_rate,
    bw.wickets,
    bw.economy
FROM batting_mvp b
LEFT JOIN bowling_mvp bw ON b.player = bw.player
UNION
SELECT 
    bw.player,
    0,
    bw.bowling_score,
    bw.bowling_score,
    'Bowler',
    NULL, NULL,
    bw.wickets,
    bw.economy
FROM bowling_mvp bw
LEFT JOIN batting_mvp b ON bw.player = b.player
WHERE b.player IS NULL
ORDER BY mvp_score DESC
LIMIT 25;


-- ────────────────────────────────────────────────────────────
--  Q6: PLAYER CLASSIFICATION
--  Elite / Star / Solid / Average / Below Average
-- ────────────────────────────────────────────────────────────
SELECT 
    player,
    mvp_score,
    player_type,
    CASE 
        WHEN mvp_score >= 70 THEN 'Elite'
        WHEN mvp_score >= 55 THEN 'Star'
        WHEN mvp_score >= 40 THEN 'Solid'
        WHEN mvp_score >= 25 THEN 'Average'
        ELSE 'Below Average'
    END AS classification
FROM (
    SELECT 
        COALESCE(b.player, bw.player) AS player,
        ROUND(CASE 
            WHEN b.player IS NOT NULL AND bw.player IS NOT NULL 
                THEN b.batting_score * 0.6 + bw.bowling_score * 0.4
            WHEN b.player IS NOT NULL THEN b.batting_score
            ELSE bw.bowling_score
        END, 2) AS mvp_score,
        CASE 
            WHEN b.player IS NOT NULL AND bw.player IS NOT NULL THEN 'All-rounder'
            WHEN b.player IS NOT NULL THEN 'Batter'
            ELSE 'Bowler'
        END AS player_type
    FROM batting_mvp b
    LEFT JOIN bowling_mvp bw ON b.player = bw.player
    UNION
    SELECT bw.player, bw.bowling_score, 'Bowler'
    FROM bowling_mvp bw
    LEFT JOIN batting_mvp b ON bw.player = b.player
    WHERE b.player IS NULL
) ranked
ORDER BY mvp_score DESC;


-- ────────────────────────────────────────────────────────────
--  Q7: UNDERRATED PLAYERS
--  High MVP score but few Player of Match awards
-- ────────────────────────────────────────────────────────────
WITH mvp AS (
    SELECT 
        COALESCE(b.player, bw.player) AS player,
        ROUND(CASE 
            WHEN b.player IS NOT NULL AND bw.player IS NOT NULL 
                THEN b.batting_score * 0.6 + bw.bowling_score * 0.4
            WHEN b.player IS NOT NULL THEN b.batting_score
            ELSE bw.bowling_score
        END, 2) AS mvp_score,
        CASE 
            WHEN b.player IS NOT NULL AND bw.player IS NOT NULL THEN 'All-rounder'
            WHEN b.player IS NOT NULL THEN 'Batter'
            ELSE 'Bowler'
        END AS player_type,
        COALESCE(b.total_runs, 0) AS total_runs,
        COALESCE(bw.wickets, 0)   AS wickets
    FROM batting_mvp b
    LEFT JOIN bowling_mvp bw ON b.player = bw.player
    UNION
    SELECT bw.player, bw.bowling_score, 'Bowler', 0, bw.wickets
    FROM bowling_mvp bw
    LEFT JOIN batting_mvp b ON bw.player = b.player
    WHERE b.player IS NULL
),
pom AS (
    SELECT player_of_match AS player, COUNT(*) AS pom_awards
    FROM matches
    WHERE player_of_match IS NOT NULL
    GROUP BY player_of_match
)
SELECT 
    m.player,
    m.mvp_score,
    COALESCE(p.pom_awards, 0) AS pom_awards,
    m.player_type,
    m.total_runs,
    m.wickets,
    'Underrated' AS recognition
FROM mvp m
LEFT JOIN pom p ON m.player = p.player
WHERE m.mvp_score >= 50
  AND COALESCE(p.pom_awards, 0) <= 3
ORDER BY m.mvp_score DESC
LIMIT 15;


-- ────────────────────────────────────────────────────────────
--  Q8: OVERRATED PLAYERS
--  Low MVP score but many Player of Match awards
-- ────────────────────────────────────────────────────────────
WITH mvp AS (
    SELECT 
        COALESCE(b.player, bw.player) AS player,
        ROUND(CASE 
            WHEN b.player IS NOT NULL AND bw.player IS NOT NULL 
                THEN b.batting_score * 0.6 + bw.bowling_score * 0.4
            WHEN b.player IS NOT NULL THEN b.batting_score
            ELSE bw.bowling_score
        END, 2) AS mvp_score,
        CASE 
            WHEN b.player IS NOT NULL AND bw.player IS NOT NULL THEN 'All-rounder'
            WHEN b.player IS NOT NULL THEN 'Batter'
            ELSE 'Bowler'
        END AS player_type
    FROM batting_mvp b
    LEFT JOIN bowling_mvp bw ON b.player = bw.player
    UNION
    SELECT bw.player, bw.bowling_score, 'Bowler'
    FROM bowling_mvp bw
    LEFT JOIN batting_mvp b ON bw.player = b.player
    WHERE b.player IS NULL
),
pom AS (
    SELECT player_of_match AS player, COUNT(*) AS pom_awards
    FROM matches
    WHERE player_of_match IS NOT NULL
    GROUP BY player_of_match
)
SELECT 
    m.player,
    m.mvp_score,
    p.pom_awards,
    m.player_type,
    'Overrated' AS recognition
FROM mvp m
JOIN pom p ON m.player = p.player
WHERE m.mvp_score <= 40
  AND p.pom_awards >= 5
ORDER BY p.pom_awards DESC
LIMIT 15;


-- ────────────────────────────────────────────────────────────
--  Q9: TEAM WIN ANALYSIS
-- ────────────────────────────────────────────────────────────
-- Q9: TEAM WIN ANALYSIS
SELECT 
    team,
    SUM(total_matches) AS total_matches,
    SUM(wins)          AS wins,
    ROUND(SUM(wins) * 100.0 / SUM(total_matches), 1) AS win_pct,
    SUM(toss_wins)     AS toss_wins,
    ROUND(SUM(toss_wins) * 100.0 / SUM(total_matches), 1) AS toss_win_pct
FROM (
    SELECT 
        team1 AS team,
        COUNT(*) AS total_matches,
        SUM(CASE WHEN winner = team1 THEN 1 ELSE 0 END) AS wins,
        SUM(CASE WHEN toss_winner = team1 THEN 1 ELSE 0 END) AS toss_wins
    FROM matches
    GROUP BY team1
    UNION ALL
    SELECT 
        team2,
        COUNT(*),
        SUM(CASE WHEN winner = team2 THEN 1 ELSE 0 END),
        SUM(CASE WHEN toss_winner = team2 THEN 1 ELSE 0 END)
    FROM matches
    GROUP BY team2
) t
GROUP BY team
HAVING total_matches >= 30
ORDER BY win_pct DESC;


-- ────────────────────────────────────────────────────────────
--  Q10: TOSS IMPACT — does winning toss help?
-- ────────────────────────────────────────────────────────────
SELECT 
    toss_decision,
    COUNT(*) AS matches,
    SUM(CASE WHEN toss_winner = winner THEN 1 ELSE 0 END) AS toss_winner_won,
    ROUND(SUM(CASE WHEN toss_winner = winner THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS win_pct
FROM matches
WHERE winner IS NOT NULL
GROUP BY toss_decision;


-- ────────────────────────────────────────────────────────────
--  Q11: BEST DEATH OVER BOWLERS (overs 16-20)
-- ────────────────────────────────────────────────────────────
SELECT 
    bowler,
    COUNT(DISTINCT match_id)                                          AS matches,
    COUNT(CASE WHEN is_wide=0 AND is_noball=0 THEN 1 END)            AS balls,
    SUM(total_runs)                                                   AS runs,
    SUM(is_wicket)                                                    AS wickets,
    ROUND(SUM(total_runs) / 
          (COUNT(CASE WHEN is_wide=0 AND is_noball=0 THEN 1 END)/6), 2) AS economy
FROM deliveries
WHERE phase = 'Death'
GROUP BY bowler
HAVING matches >= 20
   AND balls >= 100
ORDER BY economy ASC
LIMIT 15;


-- ────────────────────────────────────────────────────────────
--  Q12: BEST POWERPLAY BATTERS (overs 1-6)
-- ────────────────────────────────────────────────────────────
SELECT 
    batter,
    COUNT(DISTINCT match_id)                              AS matches,
    SUM(batsman_runs)                                     AS runs,
    COUNT(CASE WHEN is_wide=0 THEN 1 END)                AS balls,
    ROUND(SUM(batsman_runs)/COUNT(CASE WHEN is_wide=0 THEN 1 END)*100, 2) AS strike_rate,
    SUM(is_six)                                           AS sixes
FROM deliveries
WHERE phase = 'Powerplay'
GROUP BY batter
HAVING matches >= 20
   AND balls >= 100
ORDER BY strike_rate DESC
LIMIT 15;


-- ────────────────────────────────────────────────────────────
--  Q13: BEST FINISHERS (overs 17-20, strike rate)
-- ────────────────────────────────────────────────────────────
SELECT 
    batter,
    COUNT(DISTINCT match_id)                              AS matches,
    SUM(batsman_runs)                                     AS runs,
    COUNT(CASE WHEN is_wide=0 THEN 1 END)                AS balls,
    ROUND(SUM(batsman_runs)/COUNT(CASE WHEN is_wide=0 THEN 1 END)*100, 2) AS strike_rate,
    SUM(is_six)                                           AS sixes,
    SUM(is_four)                                          AS fours
FROM deliveries
WHERE over_num >= 16
GROUP BY batter
HAVING matches >= 15
   AND balls >= 80
ORDER BY strike_rate DESC
LIMIT 15;


-- ────────────────────────────────────────────────────────────
--  Q14: TEAM POWERPLAY PERFORMANCE
-- ────────────────────────────────────────────────────────────
SELECT 
    batting_team,
    COUNT(DISTINCT match_id)              AS matches,
    ROUND(AVG(total_runs), 2)             AS avg_runs_per_ball,
    SUM(batsman_runs)                     AS total_runs,
    SUM(is_wicket)                        AS wickets_lost,
    ROUND(SUM(batsman_runs)/
          COUNT(CASE WHEN is_wide=0 THEN 1 END)*100, 2) AS powerplay_sr
FROM deliveries
WHERE phase = 'Powerplay'
GROUP BY batting_team
HAVING matches >= 30
ORDER BY powerplay_sr DESC;


-- ────────────────────────────────────────────────────────────
--  Q15: MOST VALUABLE PLAYERS PER SEASON
-- ────────────────────────────────────────────────────────────
SELECT 
    season,
    player_of_match,
    COUNT(*) AS pom_awards
FROM matches
WHERE player_of_match IS NOT NULL
GROUP BY season, player_of_match
HAVING pom_awards >= 2
ORDER BY season DESC, pom_awards DESC;

SELECT DISTINCT batter 
FROM deliveries 
WHERE batter LIKE '%Dhoni%' OR batter LIKE '%MS%' OR batter LIKE '%dhoni%'; 

SELECT 
    batter,
    COUNT(DISTINCT match_id) AS matches,
    SUM(batsman_runs) AS runs,
    COUNT(CASE WHEN is_wide=0 THEN 1 END) AS balls,
    ROUND(SUM(batsman_runs)/COUNT(CASE WHEN is_wide=0 THEN 1 END)*100, 2) AS strike_rate,
    SUM(is_six) AS sixes,
    SUM(is_four) AS fours
FROM deliveries
WHERE over_num >= 16
  AND batter = 'MS Dhoni'
GROUP BY batter;

-- Run this in MySQL Workbench and export as CSV
SELECT 
    COALESCE(b.player, bw.player) AS player,
    COALESCE(b.batting_score, 0) AS batting_score,
    COALESCE(bw.bowling_score, 0) AS bowling_score,
    ROUND(CASE 
        WHEN b.player IS NOT NULL AND bw.player IS NOT NULL 
            THEN b.batting_score * 0.6 + bw.bowling_score * 0.4
        WHEN b.player IS NOT NULL THEN b.batting_score
        ELSE bw.bowling_score
    END, 2) AS mvp_score,
    CASE 
        WHEN b.player IS NOT NULL AND bw.player IS NOT NULL THEN 'All-rounder'
        WHEN b.player IS NOT NULL THEN 'Batter'
        ELSE 'Bowler'
    END AS player_type,
    COALESCE(b.total_runs, 0) AS total_runs,
    COALESCE(b.strike_rate, 0) AS strike_rate,
    COALESCE(bw.wickets, 0) AS wickets,
    COALESCE(bw.economy, 0) AS economy
FROM batting_mvp b
LEFT JOIN bowling_mvp bw ON b.player = bw.player
UNION
SELECT 
    bw.player, 0, bw.bowling_score, bw.bowling_score, 'Bowler',
    0, 0, bw.wickets, bw.economy
FROM bowling_mvp bw
LEFT JOIN batting_mvp b ON bw.player = b.player
WHERE b.player IS NULL
ORDER BY mvp_score DESC;


SELECT 
    batting_team,
    COUNT(DISTINCT match_id) AS matches,
    SUM(batsman_runs) AS total_runs,
    ROUND(SUM(batsman_runs)/COUNT(CASE WHEN is_wide=0 THEN 1 END)*100, 2) AS powerplay_sr,
    SUM(is_wicket) AS wickets_lost
FROM deliveries
WHERE phase = 'Powerplay'
GROUP BY batting_team
HAVING matches >= 30
ORDER BY powerplay_sr DESC;

SELECT 
    batter,
    COUNT(DISTINCT match_id) AS matches,
    SUM(batsman_runs) AS runs,
    COUNT(CASE WHEN is_wide=0 THEN 1 END) AS balls,
    ROUND(SUM(batsman_runs)/COUNT(CASE WHEN is_wide=0 THEN 1 END)*100, 2) AS strike_rate,
    SUM(is_six) AS sixes
FROM deliveries
WHERE phase = 'Powerplay'
GROUP BY batter
HAVING matches >= 20
AND COUNT(CASE WHEN is_wide=0 THEN 1 END) >= 100
ORDER BY strike_rate DESC
LIMIT 15;
