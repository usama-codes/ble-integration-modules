with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doae_disassembled.txt", "r", encoding="utf-8") as f:
    lines = f.readlines()

in_constructor = False
constructor_lines = []

for idx, line in enumerate(lines):
    if "public doad.ifgb$doae(byte[])" in line:
        in_constructor = True
    elif in_constructor and (line.strip().startswith("public") or line.strip().startswith("private") or line.strip().startswith("protected") or "toString" in line) and not "public doad.ifgb$doae" in line:
        in_constructor = False
        
    if in_constructor:
        constructor_lines.append(f"{idx+1}: {line.rstrip()}")

print("\n".join(constructor_lines))
