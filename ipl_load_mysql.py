import pandas as pd
import mysql.connector
from mysql.connector import Error
import math

# ─────────────────────────────────────────
#  CONFIG
# ─────────────────────────────────────────
DB_CONFIG = {
    "host":     "localhost",
    "port":     3306,
    "user":     "root",
    "password": "Anshul@2106",  # ← replace this
}
DB_NAME = "ipl_analysis"

# ─────────────────────────────────────────
#  LOAD RAW DATA
# ─────────────────────────────────────────
print("Loading raw data...")
matches    = pd.read_csv("matches.csv")
deliveries = pd.read_csv("deliveries.csv")
print(f"Matches: {len(matches)} rows")
print(f"Deliveries: {len(deliveries)} rows")

# ─────────────────────────────────────────
#  CLEAN MATCHES
# ─────────────────────────────────────────
print("\nCleaning matches...")

# Standardise team names — some teams changed names over seasons
TEAM_MAP = {
    "Delhi Daredevils":           "Delhi Capitals",
    "Kings XI Punjab":            "Punjab Kings",
    "Deccan Chargers":            "Sunrisers Hyderabad",
    "Rising Pune Supergiant":     "Rising Pune Supergiants",
    "Pune Warriors":              "Pune Warriors India",
}

for col in ["team1", "team2", "toss_winner", "winner"]:
    matches[col] = matches[col].replace(TEAM_MAP)

# Clean season column
matches["season"] = matches["season"].astype(str).str[:4].astype(int)

# Add match result flag
matches["is_tie"] = matches["result"].str.lower().str.contains("tie", na=False).astype(int)

print(f"Seasons covered: {sorted(matches['season'].unique())}")
print(f"Teams: {sorted(matches['team1'].unique())}")

# ─────────────────────────────────────────
#  CLEAN DELIVERIES
# ─────────────────────────────────────────
print("\nCleaning deliveries...")

# Merge season into deliveries
deliveries = deliveries.merge(
    matches[["id", "season"]],
    left_on="match_id", right_on="id",
    how="left"
)
deliveries.drop(columns=["id"], inplace=True)

# Flag extras types
deliveries["is_wide"]   = (deliveries["extras_type"] == "wides").astype(int)
deliveries["is_noball"] = (deliveries["extras_type"] == "noballs").astype(int)
deliveries["is_bye"]    = (deliveries["extras_type"] == "byes").astype(int)

# Flag boundaries
deliveries["is_four"] = (deliveries["batsman_runs"] == 4).astype(int)
deliveries["is_six"]  = (deliveries["batsman_runs"] == 6).astype(int)

# Phase of game
def get_phase(over):
    if over <= 5:
        return "Powerplay"
    elif over <= 15:
        return "Middle"
    else:
        return "Death"

deliveries["phase"] = deliveries["over"].apply(get_phase)

print(f"Total deliveries: {len(deliveries)}")
print(f"Wides: {deliveries['is_wide'].sum()}")
print(f"Wickets: {deliveries['is_wicket'].sum()}")

# ─────────────────────────────────────────
#  CONNECT TO MYSQL
# ─────────────────────────────────────────
print("\nConnecting to MySQL...")
try:
    conn = mysql.connector.connect(**DB_CONFIG)
    cursor = conn.cursor()
    print("Connected!")
    cursor.execute(f"CREATE DATABASE IF NOT EXISTS {DB_NAME}")
    cursor.execute(f"USE {DB_NAME}")
    print(f"Database '{DB_NAME}' ready.")
except Error as e:
    print(f"[!] Connection failed: {e}")
    exit()

# ─────────────────────────────────────────
#  LOAD INTO MYSQL
# ─────────────────────────────────────────

def clean_val(v):
    if v is None:
        return None
    if isinstance(v, float) and math.isnan(v):
        return None
    return v

def load_table(df, table_name, create_sql):
    cursor.execute(f"DROP TABLE IF EXISTS {table_name}")
    cursor.execute(create_sql)

    cols = list(df.columns)
    placeholders = ", ".join(["%s"] * len(cols))
    col_names = ", ".join(cols)
    insert_sql = f"INSERT INTO {table_name} ({col_names}) VALUES ({placeholders})"

    rows = [tuple(clean_val(v) for v in row)
            for row in df.itertuples(index=False, name=None)]

    cursor.executemany(insert_sql, rows)
    conn.commit()
    print(f"  Loaded {cursor.rowcount} rows → {table_name}")

# Load matches
print("\nLoading matches table...")
load_table(matches, "matches", """
CREATE TABLE matches (
    id              INT PRIMARY KEY,
    season          INT,
    city            VARCHAR(100),
    date            VARCHAR(20),
    match_type      VARCHAR(50),
    player_of_match VARCHAR(100),
    venue           VARCHAR(200),
    team1           VARCHAR(100),
    team2           VARCHAR(100),
    toss_winner     VARCHAR(100),
    toss_decision   VARCHAR(10),
    winner          VARCHAR(100),
    result          VARCHAR(50),
    result_margin   FLOAT,
    target_runs     FLOAT,
    target_overs    FLOAT,
    super_over      VARCHAR(5),
    method          VARCHAR(20),
    umpire1         VARCHAR(100),
    umpire2         VARCHAR(100),
    is_tie          INT
)
""")

# Load deliveries
print("Loading deliveries table (260k rows — takes ~30 seconds)...")
deliveries.rename(columns={"over": "over_num"}, inplace=True)

load_table(deliveries, "deliveries", """
CREATE TABLE deliveries (
    match_id         INT,
    inning           INT,
    batting_team     VARCHAR(100),
    bowling_team     VARCHAR(100),
    over_num         INT,
    ball             INT,
    batter           VARCHAR(100),
    bowler           VARCHAR(100),
    non_striker      VARCHAR(100),
    batsman_runs     INT,
    extra_runs       INT,
    total_runs       INT,
    extras_type      VARCHAR(20),
    is_wicket        INT,
    player_dismissed VARCHAR(100),
    dismissal_kind   VARCHAR(50),
    fielder          VARCHAR(100),
    season           INT,
    is_wide          INT,
    is_noball        INT,
    is_bye           INT,
    is_four          INT,
    is_six           INT,
    phase            VARCHAR(20)
)
""")

cursor.close()
conn.close()

print(f"\n{'='*50}")
print(f"  Data loaded into MySQL database: {DB_NAME}")
print(f"  Tables: matches, deliveries")
print(f"  Open MySQL Workbench → {DB_NAME}")
print(f"{'='*50}")
