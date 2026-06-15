import subprocess
import os

class_file = r"d:\Coding\NRF-WATCH-CONNECTION\scratch\lepu_extract\classes_extracted\com\lepu\blepro\ext\lepod\RtParam.class"

res = subprocess.run(["javap", "-p", "-c", class_file], capture_output=True, text=True, encoding="utf-8")

lines = res.stdout.split("\n")
constructor_lines = []
in_constructor = False

for line in lines:
    if "public com.lepu.blepro.ext.lepod.RtParam(byte[" in line or "com.lepu.blepro.ext.lepod.RtParam(byte[" in line:
        in_constructor = True
    elif in_constructor and line.strip().startswith("public") or line.strip().startswith("private") or line.strip().startswith("protected"):
        # We hit the next method/constructor
        # But wait, make sure it's not a helper within the constructor
        if not line.strip().startswith("public com.lepu.blepro.ext.lepod.RtParam"):
            in_constructor = False
    
    if in_constructor:
        constructor_lines.append(line)

print("\n".join(constructor_lines))
