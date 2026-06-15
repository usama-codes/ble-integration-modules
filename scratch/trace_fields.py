import re

with open(r"d:\Coding\NRF-WATCH-CONNECTION\scratch\ifgb_doae_disassembled.txt", "r", encoding="utf-8") as f:
    text = f.read()

# Find the constructor public doad.ifgb$doae(byte[])
constructor_match = re.search(r"public doad\.ifgb\$doae\(byte\[\]\);.*?Code:.*?(?=public |\Z)", text, re.DOTALL)
if not constructor_match:
    print("Constructor not found!")
    exit()

constructor_code = constructor_match.group(0)

# We want to trace instructions and variables
# Let's parse instructions: line number, offset, instruction, args
lines = constructor_code.split("\n")
instructions = []
for line in lines:
    m = re.match(r"\s*(\d+):\s*(\w+)(?:\s+(.*))?", line)
    if m:
        instructions.append((int(m.group(1)), m.group(2), m.group(3) or ""))

# Let's track:
# Current loaded array index (we trace bipush/iconst followed by istore_2 or similar, or bipush/iconst followed by copyOfRange)
current_index = 0
last_bipush = 0

print("Tracing mappings:")
for idx, (offset, op, args) in enumerate(instructions):
    if op in ["bipush", "sipush", "iconst_0", "iconst_1", "iconst_2", "iconst_3", "iconst_4", "iconst_5"]:
        val = 0
        if op == "bipush" or op == "sipush":
            val = int(args.split()[0])
        elif op.startswith("iconst_"):
            val = int(op.split("_")[1])
        last_bipush = val
    elif op == "istore_2":
        current_index = last_bipush
    elif op == "putfield":
        # Check what field is put
        field_match = re.search(r"// Field (\w+):", args)
        if field_match:
            field_name = field_match.group(1)
            print(f"Field {field_name} (assigned at offset {offset}) uses current_index={current_index}, last_bipush={last_bipush}")
