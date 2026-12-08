#!/bin/bash
set -u
echo "== the Mac =="; sw_vers; uname -m
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" /Applications/Safari.app/Contents/Info.plist | sed 's/^/Safari /'
mkdir -p site
gh release download pdftest-1 -R "$GITHUB_REPOSITORY" -p site.zip.enc -D . || exit 1
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in site.zip.enc -out site.zip -pass env:PDFTEST_KEY || exit 1
unzip -q site.zip -d site && rm site.zip site.zip.enc
python3 - <<'PY'
lines = [f"שורה {i}: זהו טקסט לבדיקה של פתיחת קובץ לעריכה. Line {i}: a test of opening a file for editing." for i in range(1, 61)]
open('/tmp/test.txt', 'w', encoding='utf-8').write("\n".join(lines) + "\n")
PY
cupsfilter -i text/plain -m application/pdf /tmp/test.txt > site/test.pdf 2>/dev/null; ls -l site/test.pdf
(cd site && python3 -m http.server 8765 --bind 127.0.0.1 >/dev/null 2>&1 &)
echo "== in a window like the program's (WKWebView, tauri://localhost) =="
swiftc -O safari-pdf/wk.swift -o /tmp/wk 2>&1 | tail -5
/tmp/wk "$PWD/site" pdftest.html 2>&1 | tail -20
echo "== in Safari =="
sudo safaridriver --enable
python3 -m venv /tmp/venv && /tmp/venv/bin/pip install --quiet selenium && /tmp/venv/bin/python safari-pdf/run.py
