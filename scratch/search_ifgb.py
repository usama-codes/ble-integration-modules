import os

files = [
    r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_disassembled.txt",
    r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doae_disassembled.txt",
    r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doab_disassembled.txt"
]

for file_path in files:
    print(f"=== File: {os.path.basename(file_path)} ===")
    for encoding in ["utf-16", "utf-16-le", "utf-8", "cp1252"]:
        try:
            with open(file_path, "r", encoding=encoding) as f:
                lines = f.readlines()
            break
        except Exception:
            pass
            
    for idx, line in enumerate(lines):
        # Search for any line loading array element, like 'baload' or references to indices
        if "baload" in line or "setHr" in line or "isLeadOff" in line or "RtParam" in line:
            # Print the context
            start = max(0, idx - 8)
            end = min(len(lines), idx + 8)
            print(f"--- Line {idx+1} ---")
            for i in range(start, end):
                print(f"{i+1}: {lines[i].rstrip()}")
