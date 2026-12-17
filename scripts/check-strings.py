#!/usr/bin/env python3
"""Confere se toda string que o compilador extraiu do app tem tradução pt-BR no Localizable.xcstrings.

Uso: scripts/check-strings.py <DerivedData>
"""
import glob
import json
import os
import sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
derived = sys.argv[1]

extracted = set()
pattern = os.path.join(derived, "Build/Intermediates.noindex/SplitLedger.build/**/*.stringsdata")
for path in glob.glob(pattern, recursive=True):
    with open(path) as handle:
        for entries in json.load(handle).get("tables", {}).values():
            extracted.update(entry["key"] for entry in entries)

with open(os.path.join(root, "SplitLedger/Resources/Localizable.xcstrings")) as handle:
    catalog = json.load(handle)["strings"]

translated = {
    key
    for key, value in catalog.items()
    if value.get("localizations", {}).get("pt-BR", {}).get("stringUnit", {}).get("state") == "translated"
}

if not extracted:
    sys.exit("Nenhuma string extraída: rode o xcodebuild build antes.")

missing = sorted(extracted - translated)
unused = sorted(set(catalog) - extracted)
for key in missing:
    print(f"sem tradução pt-BR: {key!r}")
for key in unused:
    print(f"no catálogo, mas não usada: {key!r}")
if missing or unused:
    sys.exit(1)
print(f"{len(extracted)} strings, todas traduzidas para pt-BR.")
