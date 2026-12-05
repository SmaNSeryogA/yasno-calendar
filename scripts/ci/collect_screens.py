"""Извлекает именованные PNG из вложений XCTest, экспортированных xcresulttool."""
import json
import shutil
import sys
from pathlib import Path

source, output = map(Path, sys.argv[1:3])
manifest = json.loads((source / "manifest.json").read_text())
attachments = [item for test in manifest for item in test["attachments"]]
for name in sys.argv[3:]:
    matches = [item for item in attachments if name in item.get("suggestedHumanReadableName", "")]
    if len(matches) != 1:
        sys.exit(f"{name}: найдено вложений {len(matches)}, ожидалось одно")
    path = source / matches[0]["exportedFileName"]
    if not path.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"):
        sys.exit(f"{name}: вложение не содержит PNG")
    target = output / (name + ".png")
    shutil.copyfile(path, target)
    print(f"{target.name}: {target.stat().st_size} байт")
