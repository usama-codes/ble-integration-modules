with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doae_disassembled.txt", "r", encoding="utf-8") as f:
    text = f.read()

import re
# Match the method: public final int dob();
pattern = r"public final int dob\(\);.*?Code:.*?(?=\r?\n\s*(?:public|private|protected|static)|\Z)"
match = re.search(pattern, text, re.DOTALL)
if match:
    print(match.group(0).strip())
