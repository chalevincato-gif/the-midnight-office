"""Inventory code-owned player copy for the next translation pass.

Run from any directory with Python 3. The output includes candidate strings
from every gameplay presenter and case definition. Review the marked
candidate rows before moving them to the runtime catalogue.
"""

import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STRING = re.compile(r'"(?:[^"\\]|\\.)*"')
VISIBLE_KEY = re.compile(r'"(?:name|description|significance|location|label|response|reason|hint|summary|title|record|options)"\s*[:=]')
TARGET_CALL = re.compile(r"Widgets\.(text|button|choice)|\.text\s*=|add_item\(|(?:_sign|_wall_sign|_notify|_copy|_headline|_caption|_target)\(")


def candidates():
    paths = sorted((ROOT / "ui").rglob("*.gd")) + sorted((ROOT / "scripts").rglob("*.gd"))
    paths += sorted((ROOT / "resources" / "cases").glob("*.tres"))
    for path in paths:
        source = path.read_text(encoding="utf-8-sig")
        for item in STRING.finditer(source):
            copy = item.group()[1:-1]
            if not re.search(r"[A-Za-z]{2,}", copy):
                continue
            if copy.startswith(("res://", "user://", "#")) or re.fullmatch(r"[A-Za-z0-9_./-]+", copy):
                continue
            start = source.rfind("\n", 0, item.start()) + 1
            end = source.find("\n", item.end())
            statement = source[start:end if end != -1 else len(source)]
            kind = "visible surface" if TARGET_CALL.search(statement) or VISIBLE_KEY.search(statement) else "review"
            yield path.relative_to(ROOT).as_posix(), source.count("\n", 0, item.start()) + 1, kind, copy


if __name__ == "__main__":
    report = ROOT / "docs" / "localization-inventory.tsv"
    with report.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(["Source", "Line", "Classification", "English source"])
        writer.writerows(candidates())
