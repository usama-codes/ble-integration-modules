import re

for encoding in ["utf-16", "utf-16-le", "utf-8", "cp1252"]:
    try:
        with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\doef_disassembled.txt", "r", encoding=encoding) as f:
            text = f.read()
        print(f"Read disassembly using: {encoding}")
        break
    except Exception:
        pass

lines = text.split("\n")
for idx, line in enumerate(lines):
    if "com/lepu/blepro/ext/lepod/RtParam.set" in line:
        field_setter = re.search(r"Method com/lepu/blepro/ext/lepod/RtParam\.(\w+):", line).group(1)
        # Search backwards for the last invokevirtual of doad/ifgb$doae
        getter = "Unknown"
        for i in range(max(0, idx-12), idx):
            if "doad/ifgb$doae." in lines[i]:
                m = re.search(r"Method doad/ifgb\$doae\.(\w+):", lines[i])
                if m:
                    getter = m.group(1)
        print(f"RtParam.{field_setter} is set from doae.{getter}")
