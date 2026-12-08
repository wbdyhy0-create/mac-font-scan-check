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
sudo safaridriver --enable
python3 -m pip install --quiet --break-system-packages selenium 2>/dev/null || python3 -m pip install --quiet selenium
python3 safari-pdf/run.py
