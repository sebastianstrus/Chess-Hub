import csv, json, zstandard as zstd, io

# Download from: https://database.lichess.org/lichess_db_puzzle.csv.zst
INPUT_FILE = "lichess_db_puzzle.csv.zst"
OUTPUT_FILE = "puzzles.json"

# Filtering criteria for "best" puzzles
MIN_RATING = 1200
MAX_RATING = 1800
MIN_POPULARITY = 90      # Only highly upvoted puzzles
MIN_NB_PLAYS = 1000      # Well-tested puzzles
MAX_RATING_DEVIATION = 75  # Stable rating = reliable difficulty
LIMIT = 50000             # How many to bundle

puzzles = []

with open(INPUT_FILE, "rb") as fh:
    dctx = zstd.ZstdDecompressor()
    stream = dctx.stream_reader(fh)
    text = io.TextIOWrapper(stream, encoding="utf-8")
    reader = csv.DictReader(text)

    for row in reader:
        if len(puzzles) >= LIMIT:
            break
        if (MIN_RATING <= int(row["Rating"]) <= MAX_RATING
                and int(row["Popularity"]) >= MIN_POPULARITY
                and int(row["NbPlays"]) >= MIN_NB_PLAYS
                and int(row["RatingDeviation"]) <= MAX_RATING_DEVIATION):
            puzzles.append({
                "id": row["PuzzleId"],
                "fen": row["FEN"],
                "moves": row["Moves"].split(),   # ["e2e4", "e7e5", ...]
                "rating": int(row["Rating"]),
                "popularity": int(row["Popularity"]),
                "themes": row["Themes"].split(),
                "gameUrl": row["GameUrl"]
            })

with open(OUTPUT_FILE, "w") as f:
    json.dump(puzzles, f)

print(f"Exported {len(puzzles)} puzzles")
