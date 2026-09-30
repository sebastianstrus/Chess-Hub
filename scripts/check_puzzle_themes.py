#!/usr/bin/env python3
"""Checks that every puzzle in puzzles.json maps to at least one of the app's PuzzleTheme categories.

Usage: python3 scripts/check_puzzle_themes.py [path/to/puzzles.json]
"""
import json
import sys
from collections import Counter

# Keep in sync with PuzzleTheme.lichessKey (Chess Hub/Chess Hub/Models/PuzzleTheme.swift).
# otherEndgame/otherMiddlegame are synthetic (not real Lichess tags) and are
# subsets of endgame/middlegame, so they're intentionally excluded here.
CATEGORY_KEYS = {
    "mateIn1", "mateIn2", "mateIn3", "mateIn4", "mateIn5",
    "fork", "pin", "skewer", "discoveredAttack", "discoveredCheck", "doubleCheck",
    "sacrifice", "backRankMate", "hangingPiece", "deflection", "attraction",
    "clearance", "intermezzo", "trappedPiece", "capturingDefender", "zugzwang",
    "quietMove", "defensiveMove", "advancedPawn", "promotion", "kingsideAttack",
    "queensideAttack", "exposedKing", "attackingF2F7", "operaMate", "pillsburysMate",
    "endgame", "pawnEndgame", "rookEndgame", "bishopEndgame", "knightEndgame",
    "queenEndgame", "queenRookEndgame", "opening", "middlegame",
}

# Real categories only (excludes the three phase umbrellas) — used to compute
# the "Other Endgame" / "Other Middlegame" exclusive counts, matching
# PuzzleTheme.specificTacticalKeys / PuzzleStore.effectiveThemeKeys(for:).
SPECIFIC_KEYS = CATEGORY_KEYS - {"endgame", "middlegame", "opening"}


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "Chess Hub/Chess Hub/Resources/puzzles.json"
    with open(path, "r") as f:
        puzzles = json.load(f)

    total = len(puzzles)
    uncategorized = []
    missing_theme_counter = Counter()
    other_endgame = 0
    other_middlegame = 0

    for p in puzzles:
        themes = set(p.get("themes", []))
        if themes.isdisjoint(CATEGORY_KEYS):
            uncategorized.append(p["id"])
            for t in themes:
                missing_theme_counter[t] += 1

        is_specific = not themes.isdisjoint(SPECIFIC_KEYS)
        if not is_specific:
            if "endgame" in themes:
                other_endgame += 1
            if "middlegame" in themes:
                other_middlegame += 1

    print(f"Total puzzles: {total}")
    print(f"Categories: {len(CATEGORY_KEYS)} real + otherEndgame + otherMiddlegame + favorites")
    print(f"Uncategorized puzzles (no match to any category): {len(uncategorized)}")
    print(f"Other Endgame (endgame, no other specific tag):    {other_endgame}")
    print(f"Other Middlegame (middlegame, no other specific tag): {other_middlegame}")
    if uncategorized:
        print(f"Sample IDs: {uncategorized[:20]}")
        print("\nMost common theme tags on uncategorized puzzles:")
        for theme, count in missing_theme_counter.most_common(20):
            print(f"  {theme}: {count}")


if __name__ == "__main__":
    main()
