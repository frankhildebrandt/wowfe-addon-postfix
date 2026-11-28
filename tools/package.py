#!/usr/bin/env python3
"""Create a directly installable zip; needs only Python's standard library."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
addon = root / "Postfix"
toc = addon / "Postfix.toc"
lines = toc.read_text().splitlines()
version = next(line.split(":", 1)[1].strip() for line in lines if line.startswith("## Version:"))
modules = [line.strip() for line in lines if line.strip() and not line.startswith("#")]
for module in modules:
    if not (addon / module).is_file():
        raise SystemExit("Fehlende Add-on-Datei: " + module)
destination = root / "dist" / ("Postfix-" + version + ".zip")
destination.parent.mkdir(exist_ok=True)
with ZipFile(destination, "w", ZIP_DEFLATED) as archive:
    for name in ["Postfix.toc", "Icon.tga"] + modules:
        archive.write(addon / name, "Postfix/" + name)
    archive.write(root / "README.md", "Postfix/README.md")
    archive.write(root / "LICENSE", "Postfix/LICENSE")
    archive.write(root / "assets/postfix.jpg", "Postfix/assets/postfix.jpg")
print(destination)
