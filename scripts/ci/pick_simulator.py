#!/usr/bin/env python3
"""Выбирает самый новый доступный iPhone-симулятор (предпочтительно «iPhone NN Pro»)
и печатает строки для $GITHUB_OUTPUT: udid, name, os."""
import json
import re
import subprocess
import sys

data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
best = None
for runtime, devices in data.get("devices", {}).items():
    match = re.search(r"iOS-(\d+)-(\d+)(?:-(\d+))?", runtime)
    if not match:
        continue
    version = tuple(int(part) for part in match.groups() if part is not None)
    if version < (18, 0):
        continue
    for device in devices:
        name = device.get("name", "")
        if not name.startswith("iPhone"):
            continue
        if re.fullmatch(r"iPhone \d+ Pro", name):
            preference = 2
        elif not any(word in name for word in ("Pro", "Plus", "Max", "mini", "SE")):
            preference = 1
        else:
            preference = 0
        key = (version, preference, name)
        if best is None or key > best[0]:
            best = (key, device["udid"], name, ".".join(str(part) for part in version))

if best is None:
    sys.exit("Не найден ни один доступный iPhone-симулятор с iOS 18 или новее")

print(f"udid={best[1]}")
print(f"name={best[2]}")
print(f"os={best[3]}")
