import re

with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doae_disassembled.txt", "r", encoding="utf-8") as f:
    text = f.read()

constructor_match = re.search(r"public doad\.ifgb\$doae\(byte\[\]\);.*?Code:.*?(?=public |\Z)", text, re.DOTALL)
constructor_code = constructor_match.group(0)

lines = constructor_code.split("\n")

# Find each putfield and trace back to the last baload / copyOfRange
for idx, line in enumerate(lines):
    if "putfield" in line:
        field_name = re.search(r"Field (\w+):", line).group(1)
        # Search backwards for the most recent baload or copyOfRange
        context = []
        for i in range(max(0, idx - 12), idx + 1):
            context.append(lines[i].strip())
        print(f"=== Field: {field_name} ===")
        print("\n".join(context))
        print()
