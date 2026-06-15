with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doae_disassembled.txt", "r", encoding="utf-8") as f:
    text = f.read()

import re
constructor_match = re.search(r"public doad\.ifgb\$doae\(byte\[\]\);.*?Code:.*?(?=public |\Z)", text, re.DOTALL)
lines = constructor_match.group(0).split("\n")

# Print lines with their indices to see the full constructor logic
for idx, line in enumerate(lines[:300]):
    print(f"{idx}: {line}")
