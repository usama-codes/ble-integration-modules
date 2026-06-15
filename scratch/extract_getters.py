import re

with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doae_disassembled.txt", "r", encoding="utf-8") as f:
    text = f.read()

getters = [
    "dobk", "dobi", "dobj", "dobl", "dobm", "dobn", "doc", "doca", "docb", "docd", "doaf", "doa", "doab"
]

for getter in getters:
    # Match the method block, e.g. public final boolean dobk();
    # Code: ...
    # ending with a return instruction or the next method/declaration
    pattern = r"public final (?:boolean|int|float) " + re.escape(getter) + r"\(\);.*?Code:.*?(?=\r?\n\s*(?:public|private|protected|static)|\Z)"
    match = re.search(pattern, text, re.DOTALL)
    if match:
        print(f"=== Method: {getter} ===")
        print(match.group(0).strip())
        print()
    else:
        print(f"Method: {getter} NOT found!")
