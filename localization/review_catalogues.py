"""Validate required Chinese copy, format arguments and plot identifiers."""
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ARGUMENTS = re.compile(r"%(?:0?\d*)[dfs]")
CLUE = re.compile(r"(?<![A-Za-z0-9])(?:BD-17|W-3|MF-217|R[-–]04|L04|02:17|21:10|20:45|20:52|20:55|20:57|21:04)(?![A-Za-z0-9])")


def review(path):
    with path.open(encoding="utf-8-sig", newline="") as source:
        rows = list(csv.DictReader(source))
    seen = set()
    for row in rows:
        key = row["keys"]
        english = row.get("en", key)
        chinese = row["zh_CN"]
        assert key and key not in seen and chinese, (path, key, "duplicate or empty")
        seen.add(key)
        assert ARGUMENTS.findall(english) == ARGUMENTS.findall(chinese), (path, key, "format arguments")
        markers = lambda text: {v.replace("–", "-") for v in CLUE.findall(text)}
        assert markers(english) <= markers(chinese), (path, key, "clue marking")
    return len(rows)


if __name__ == "__main__":
    for filename in ("ui.csv", "case_copy.csv", "display.csv"):
        print(filename, review(ROOT / filename))
