import os

search_dir = r"d:\Coding\NRF-WATCH-CONNECTION\scratch\lepu_extract\classes_extracted"
target_ref = b"com/lepu/blepro/ext/lepod/RtParam"
target_ref2 = b"com/lepu/blepro/ext/lepod/RtData"

print("Classes referencing lepod/RtParam or lepod/RtData:")
for root, dirs, files in os.walk(search_dir):
    for file in files:
        if file.endswith(".class"):
            path = os.path.join(root, file)
            try:
                with open(path, 'rb') as f:
                    content = f.read()
                    if target_ref in content or target_ref2 in content:
                        rel_path = os.path.relpath(path, search_dir)
                        print(rel_path)
            except Exception:
                pass
