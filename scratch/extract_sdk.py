import zipfile
import os
import shutil

aar_path = r"d:\Coding\NRF-WATCH-CONNECTION\scratch\lepu_demo\app\libs\lepu-blepro-1.3.4.aar"
extract_dir = r"d:\Coding\NRF-WATCH-CONNECTION\scratch\lepu_extract"

if os.path.exists(extract_dir):
    shutil.rmtree(extract_dir)
os.makedirs(extract_dir)

# Extract AAR
with zipfile.ZipFile(aar_path, 'r') as zip_ref:
    zip_ref.extractall(extract_dir)

jar_path = os.path.join(extract_dir, "classes.jar")
jar_extract_dir = os.path.join(extract_dir, "classes_extracted")
os.makedirs(jar_extract_dir)

# Extract classes.jar
with zipfile.ZipFile(jar_path, 'r') as zip_ref:
    zip_ref.extractall(jar_extract_dir)

# Search for lepod or RtParam/RtData class files
print("Found class files in lepod package:")
for root, dirs, files in os.walk(jar_extract_dir):
    for file in files:
        if "lepod" in root.lower() or "bbsm" in root.lower():
            if file.endswith(".class"):
                rel_path = os.path.relpath(os.path.join(root, file), jar_extract_dir)
                print(rel_path)
