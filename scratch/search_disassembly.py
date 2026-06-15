# Try different encodings due to powershell redirect output format
for encoding in ["utf-16", "utf-16-le", "utf-8", "cp1252"]:
    try:
        with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\doef_disassembled.txt", "r", encoding=encoding) as f:
            lines = f.readlines()
        print(f"Successfully read using encoding: {encoding}")
        break
    except Exception as e:
        pass

for idx, line in enumerate(lines):
    if "com/lepu/blepro/ext/lepod/RtParam" in line or "com/lepu/blepro/ext/lepod/RtData" in line:
        print(f"--- Line {idx+1} ---")
        start = max(0, idx - 15)
        end = min(len(lines), idx + 20)
        for i in range(start, end):
            print(f"{i+1}: {lines[i].rstrip()}")
