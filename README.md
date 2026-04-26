# IPL Intelligence Dashboard 🏏

## The Problem I Was Solving
Everyone has IPL opinions. Nobody has IPL proof. I wanted to answer 
three questions with data: Who is actually the best player? Who is 
underrated? Does winning the toss really matter?

## What I Built
A custom MVP scoring system using 260,920 ball-by-ball deliveries 
across 16 IPL seasons — normalized 7 metrics into one composite score.

## The Surprising Findings

### Finding 1 — Bowlers dominate true value
Malinga (88), Chahal (86), Bumrah (85) top the MVP scores.
Most people think IPL belongs to batters. The data disagrees.

### Finding 2 — Zaheer Khan is the most underrated player ever
MVP score of 68.67 — top 10 all time. Only 1 Player of Match award
in his entire IPL career. The POM system is biased towards 
match-winning batting performances.

### Finding 3 — MS Dhoni is not the best finisher by data
Death over strike rate: 189. Sounds great until you see AB de Villiers
at 233, RR Pant at 207, CH Gayle at 206. Dhoni's real value was
leadership — which data can't capture.

### Finding 4 — Toss impact is real but small
Teams fielding first win 54% vs 45% when batting first.
Chasing works in IPL — but it's not a guarantee.

### Finding 5 — RCB's star power problem
Despite having Kohli, ABD and Gayle — RCB win rate is only 48%.
Gujarat Titans, the newest franchise, lead at 62%.

## The MVP Formula

Batting Score = (Runs × 0.40) + (Strike Rate × 0.35) + (Boundary % × 0.25)
Bowling Score = (Wickets × 0.40) + (Economy × 0.35) + (Bowling SR × 0.25)
MVP Score = Batting Score × 0.60 + Bowling Score × 0.40

All metrics normalized to 0-100 scale using Min-Max normalization
before combining — making runs and wickets directly comparable.

## Tools Used
| Tool | Purpose |
|------|---------|
| Python + pandas | Data cleaning, feature engineering |
| MySQL | Storing 260K deliveries, complex SQL queries |
| Power BI | 3-page IPL themed dashboard |

## Files
| File | Description |
|------|-------------|
| ipl_load_mysql.py | Cleans and loads data into MySQL |
| ipl_analysis_queries.sql | 15 SQL queries including MVP views |
| mvp_scores.csv | Final MVP scores for all qualified players |
| best_finishers.csv | Death over strike rates |
| death_bowlers.csv | Best bowlers in overs 16-20 |
| IPL_Intelligence_Dashboard.pbix.pdf | 3-page Power BI dashboard |

## Dashboard Pages
- **Page 1** — Player Intelligence: MVP scores, run scorers, wicket takers
- **Page 2** — Team Analysis: Win %, toss impact, underrated players
- **Page 3** — Phase Analysis: Powerplay vs death overs specialists

## How to Run
1. pip install pandas mysql-connector-python
2. Place matches.csv and deliveries.csv in folder
3. python ipl_load_mysql.py
4. Open ipl_analysis_queries.sql in MySQL Workbench
5. View IPL_Intelligence_Dashboard.pbix.pdf for results
