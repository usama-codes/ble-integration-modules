import subprocess
import os

files = [
    ("ifgb_doae_disassembled.txt", r"d:\Coding\NRF-WATCH-CONNECTION\scratch\lepu_extract\classes_extracted\doad\ifgb$doae.class"),
    ("ifgb_doab_disassembled.txt", r"d:\Coding\NRF-WATCH-CONNECTION\scratch\lepu_extract\classes_extracted\doad\ifgb$doab.class")
]

for out_name, in_path in files:
    res = subprocess.run(["javap", "-p", "-c", in_path], capture_output=True, text=True, encoding="utf-8")
    out_path = os.path.join(r"d:\Coding\NRF-WATCH-CONNECTION\scratch", out_name)
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(res.stdout)
    print(f"Disassembled {in_path} to {out_path}")
