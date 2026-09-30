#!/usr/bin/env python3
"""Checks that every puzzle in puzzles.json maps to at least one of the app's 13 PuzzleTheme categories.

Usage: python3 scripts/check_puzzle_themes.py [path/to/puzzles.json]
"""
import json
import sys
from collections import Counter

# Keep in sync with PuzzleTheme.lichessKey (Chess Hub/Chess Hub/Models/PuzzleTheme.swift)
CATEGORY_KEYS = {
    "mateIn1",
    "mateIn2",
    "mateIn3",
    "mateIn4",
    "fork",
    "pin",
    "skewer",
    "discoveredAttack",
    "sacrifice",
    "backRankMate",
    "hangingPiece",
    "deflection",
    "endgame",
    "opening",
    "middlegame",
}

def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "Chess Hub/Chess Hub/Resources/puzzles.json"
    with open(path, "r") as f:
        puzzles = json.load(f)

    total = len(puzzles)
    uncategorized = []
    missing_theme_counter = Counter()

    for p in puzzles:
        themes = set(p.get("themes", []))
        if themes.isdisjoint(CATEGORY_KEYS):
            uncategorized.append(p["id"])
            for t in themes:
                missing_theme_counter[t] += 1

    print(f"Total puzzles: {total}")
    print(f"Uncategorized puzzles (no match to any of the 13 categories): {len(uncategorized)}")
    if uncategorized:
        print(f"Sample IDs: {uncategorized[:20]}")
        print("\nMost common theme tags on uncategorized puzzles:")
        for theme, count in missing_theme_counter.most_common(20):
            print(f"  {theme}: {count}")

if __name__ == "__main__":
    main()
