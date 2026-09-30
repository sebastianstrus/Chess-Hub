#!/usr/bin/env python3
"""Checks that every puzzle in puzzles.json maps to at least one of the app's PuzzleTheme categories.

Usage: python3 scripts/check_puzzle_themes.py [path/to/puzzles.json]
"""
import json
import sys
from collections import Counter

# Keep in sync with PuzzleTheme.lichessKey (Chess Hub/Chess Hub/Models/PuzzleTheme.swift).
# There is no standalone "Endgame" / "Middlegame" category anymore — every
# endgame/middlegame puzzle is covered either by a specific tag below or by
# the synthetic otherEndgame/otherMiddlegame catch-all (see
# PuzzleTheme.specificTacticalKeys / PuzzleStore.effectiveThemeKeys(for:)).
SPECIFIC_KEYS = {
    "mateIn1", "mateIn2", "mateIn3", "mateIn4", "mateIn5",
    "fork", "pin", "skewer", "discoveredAttack", "discoveredCheck", "doubleCheck",
    "sacrifice", "backRankMate", "hangingPiece", "deflection", "attraction",
    "clearance", "intermezzo", "trappedPiece", "capturingDefender", "zugzwang",
    "quietMove", "defensiveMove", "advancedPawn", "promotion", "kingsideAttack",
    "queensideAttack", "exposedKing", "attackingF2F7", "operaMate", "pillsburysMate",
    "pawnEndgame", "rookEndgame", "bishopEndgame", "knightEndgame",
    "queenEndgame", "queenRookEndgame",
}
PHASE_KEYS = {"opening"}  # "endgame"/"middlegame" are handled via the Other-bucket logic below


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
        is_specific = not themes.isdisjoint(SPECIFIC_KEYS)
        is_opening = not themes.isdisjoint(PHASE_KEYS)
        covered = is_specific or is_opening

        if "endgame" in themes and not is_specific:
            other_endgame += 1
            covered = True
        if "middlegame" in themes and not is_specific:
            other_middlegame += 1
            covered = True

        if not covered:
            uncategorized.append(p["id"])
            for t in themes:
                missing_theme_counter[t] += 1

    print(f"Total puzzles: {total}")
    print(f"Categories: {len(SPECIFIC_KEYS)} specific + opening + otherEndgame + otherMiddlegame + favorites"
          f" = {len(SPECIFIC_KEYS) + 4}")
    print(f"Uncategorized puzzles (no match to any category): {len(uncategorized)}")
    print(f"Other Endgame (endgame, no other specific tag):       {other_endgame}")
    print(f"Other Middlegame (middlegame, no other specific tag): {other_middlegame}")
    if uncategorized:
        print(f"Sample IDs: {uncategorized[:20]}")
        print("\nMost common theme tags on uncategorized puzzles:")
        for theme, count in missing_theme_counter.most_common(20):
            print(f"  {theme}: {count}")


if __name__ == "__main__":
    main()
