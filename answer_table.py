"""Convert MySQL batch output into a Markdown table with the exact SQL used."""
from pathlib import Path
import re
import sys

sql = (Path(__file__).parent / "sql/02_answers.sql").read_text(encoding="utf-8")
questions = re.split(r"(?m)^-- (?=Q\d+\.)", sql)[1:]
lines = iter(Path(sys.argv[1]).read_text(encoding="utf-8-sig").splitlines())
# Expected result sizes in challenge v1.1, including all four cities.
sizes = [1, 4, 1, 2, 2, 2, 1, 1, 2, 1, 1, 1]
output = ["# Zippto Night Owl | MySQL answers", "",
          "Money in INR. Percentage columns use a 0–100 scale. All dates use IST.", ""]
for section, size in zip(questions, sizes, strict=True):
    heading, query = section.strip().split("\n", 1)
    fields = next(lines).split("\t")
    output += ["## " + heading, "", "| " + " | ".join(fields) + " |",
               "|" + "---|" * len(fields)]
    for _ in range(size):
        values = next(lines).split("\t")
        if len(values) != len(fields):
            raise ValueError("Unexpected result shape for " + heading)
        output.append("| " + " | ".join(values) + " |")
    output += ["", "```sql", query, "```", ""]
if next(lines, None) is not None:
    raise ValueError("Unexpected additional results")
Path("ANSWERS.md").write_text("\n".join(output), encoding="utf-8")
