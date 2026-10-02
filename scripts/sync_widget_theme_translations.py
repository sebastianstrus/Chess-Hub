#!/usr/bin/env python3
"""One-off script: copies the localized puzzle-theme-tag display names from
the main app's Localizable.xcstrings into the DailyPuzzleWidget target's
Localizable.xcstrings (a separate extension target can't see the main app's
PuzzleTheme.swift / String(localized:) keys, so its Themes row needs its own
copies of the same translated strings). Safe to re-run — skips keys that
already exist in the widget catalog.
"""
import json
import sys

TAG_TO_NAME_PATH = "/tmp/tag_to_name.json"


def main(main_catalog_path, widget_catalog_path):
    with open(TAG_TO_NAME_PATH, encoding="utf-8") as f:
        tag_to_name = json.load(f)
    names = sorted(set(tag_to_name.values()))

    with open(main_catalog_path, encoding="utf-8") as f:
        main_cat = json.load(f)

    with open(widget_catalog_path, encoding="utf-8") as f:
        widget_cat = json.load(f)

    added = 0
    skipped = 0
    for name in names:
        if name in widget_cat["strings"]:
            skipped += 1
            continue
        widget_cat["strings"][name] = main_cat["strings"][name]
        added += 1

    with open(widget_catalog_path, "w", encoding="utf-8") as f:
        json.dump(widget_cat, f, ensure_ascii=False, indent=2, sort_keys=False)
        f.write("\n")

    print(f"{widget_catalog_path}: added {added} keys, skipped {skipped} (already present)")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
