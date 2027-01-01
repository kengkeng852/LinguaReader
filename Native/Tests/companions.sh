#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/batch"
cp Resources/Tutor.json "$work/"
python3 - "$work/batch" <<'PY'
from pathlib import Path
import json,sys,zipfile
for i in range(50):
    name = f"Test {i}"
    base = Path(sys.argv[1])/name
    with zipfile.ZipFile(base.with_suffix(".epub"),"w") as z:
        z.writestr("META-INF/container.xml",'<container><rootfile full-path="book.opf"/></container>')
        z.writestr("book.opf",f'<package><title>{name}</title><manifest><item id="c" href="page.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="c"/></spine></package>')
        z.writestr("page.xhtml",f'<html><body><p>Reading {name}</p></body></html>')
    base.with_suffix(".study.json").write_text(json.dumps(dict(version=1,notes=[dict(paragraph=1,words=[["Reading",name]])])))
PY
swiftc -DLEAF_TEST -target arm64-apple-macos14.0 -swift-version 5 -whole-module-optimization Vendor/Sources/ZIPFoundation/*.swift Sources/*.swift Tests/Companions.swift -o "$work/pair"
"$work/pair" "$1" "$2" "$work/batch"
