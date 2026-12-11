#!/usr/bin/env python3
"""Builds App/Resources/puzzles.sqlite from the lichess puzzle database (CC0).

Download first (about 300 MB):
  curl -L -o .data/lichess_db_puzzle.csv.zst https://database.lichess.org/lichess_db_puzzle.csv.zst
Then:
  python3 -I scripts/build-puzzles.py .data/lichess_db_puzzle.csv.zst App/Resources/puzzles.sqlite

Keeps well-tested, popular puzzles, spread evenly across ratings 400-3000 (up to PER_BUCKET per 50 points).
Deterministic: same input, same output.
"""
import csv, hashlib, io, os, sqlite3, subprocess, sys

PER_BUCKET = 1900          # 52 buckets of 50 points -> ~100k puzzles
MIN_PLAYS = 300
MIN_POPULARITY = 75
MAX_DEVIATION = 90
LO, HI, STEP = 400, 3000, 50

def main(src, dst):
    proc = subprocess.Popen(["zstd", "-dc", src], stdout=subprocess.PIPE)
    reader = csv.reader(io.TextIOWrapper(proc.stdout, encoding="utf-8"))
    header = next(reader)
    col = {k: i for i, k in enumerate(header)}
    buckets = {}
    seen = 0
    for row in reader:
        seen += 1
        try:
            rating = int(row[col["Rating"]]); dev = int(row[col["RatingDeviation"]])
            pop = int(row[col["Popularity"]]); plays = int(row[col["NbPlays"]])
        except ValueError:
            continue
        if dev > MAX_DEVIATION or pop < MIN_POPULARITY or plays < MIN_PLAYS:
            continue
        if not (LO <= rating < HI):
            continue
        b = (rating - LO) // STEP
        pid = row[col["PuzzleId"]]
        # stable pseudo-random rank per puzzle, keep the PER_BUCKET smallest
        key = hashlib.blake2b(pid.encode(), digest_size=8).digest()
        lst = buckets.setdefault(b, [])
        lst.append((key, pid, row[col["FEN"]], row[col["Moves"]], rating, row[col["Themes"]]))
        if len(lst) > PER_BUCKET * 4:
            lst.sort(); del lst[PER_BUCKET:]
    proc.wait()
    rows = []
    for b, lst in sorted(buckets.items()):
        lst.sort(); rows += lst[:PER_BUCKET]
    if os.path.exists(dst):
        os.replace(dst, dst + ".old")
    db = sqlite3.connect(dst)
    db.executescript("""
      PRAGMA page_size=4096;
      CREATE TABLE puzzles(id TEXT PRIMARY KEY, fen TEXT NOT NULL, moves TEXT NOT NULL,
                           rating INTEGER NOT NULL, themes TEXT NOT NULL) WITHOUT ROWID;
    """)
    db.executemany("INSERT INTO puzzles VALUES (?,?,?,?,?)",
                   [(pid, fen, moves, rating, " " + themes + " ") for _, pid, fen, moves, rating, themes in rows])
    db.execute("CREATE INDEX puzzles_rating ON puzzles(rating)")
    db.commit(); db.execute("VACUUM"); db.close()
    if os.path.exists(dst + ".old"):
        os.remove(dst + ".old")
    print(f"scanned {seen} puzzles, kept {len(rows)} -> {dst} ({os.path.getsize(dst)/1e6:.1f} MB)")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
