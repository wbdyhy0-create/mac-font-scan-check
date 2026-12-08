#!/bin/bash
# Starts the published program, chooses Hebrew, and opens a PDF for editing (File > Open PDF for editing), as a person would.
set -u
APP_NAME="eMood Trial 30"
OUT="$PWD/out"
mkdir -p "$OUT"
AX() { osascript -l JavaScript speed-check/ax.js "$APP_NAME" "$@" 2>&1; }
pressed() { case "$1" in PRESSED*|CLICKED*) return 0 ;; *) return 1 ;; esac; }
shot() { screencapture -x "$OUT/$1.png"; }
keys() { osascript -e "tell application \"System Events\" to $1" 2>&1; }

echo "== the Mac =="
sw_vers; uname -m; sysctl -n machdep.cpu.brand_string hw.memsize 2>/dev/null
system_profiler SPDisplaysDataType 2>/dev/null | grep -E "Chipset|Metal" | head -4
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" /Applications/Safari.app/Contents/Info.plist 2>/dev/null | sed 's/^/Safari /'

echo "== a test PDF (Hebrew and English text, made on this Mac) =="
mkdir -p /tmp/pdf-check
python3 - <<'PY'
lines = []
for i in range(1, 61):
    lines.append(f"שורה {i}: זהו טקסט לבדיקה של פתיחת קובץ לעריכה. Line {i}: a test of opening a file for editing.")
    if i % 12 == 0:
        lines.append("")
open('/tmp/pdf-check/test.txt', 'w', encoding='utf-8').write("\n".join(lines) + "\n")
PY
cupsfilter -i text/plain -m application/pdf /tmp/pdf-check/test.txt > /tmp/pdf-check/test.pdf 2>"$OUT/cupsfilter.txt"
ls -l /tmp/pdf-check/test.pdf
if [ ! -s /tmp/pdf-check/test.pdf ]; then
  pip3 install --quiet --break-system-packages reportlab 2>/dev/null || pip3 install --quiet reportlab
  python3 - <<'PY'
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
pdfmetrics.registerFont(TTFont('He', '/System/Library/Fonts/Supplemental/Arial Unicode.ttf'))
c = canvas.Canvas('/tmp/pdf-check/test.pdf')
for page in range(3):
    c.setFont('He', 12)
    for i in range(40):
        c.drawRightString(550, 780 - i * 18, f"Line {page*40+i+1}: a test of opening a file for editing. זהו טקסט לבדיקה")
    c.showPage()
c.save()
PY
  ls -l /tmp/pdf-check/test.pdf
fi
cp /tmp/pdf-check/test.pdf "$OUT/test.pdf"

echo "== the program =="
arch=$(uname -m)
if [ "$arch" = "arm64" ]; then pat="aarch64"; else pat="x86_64"; fi
gh release download "$RELEASE_TAG" -R "$RELEASE_REPO" -p "*${pat}.app.tar.gz" -D dl || exit 1
mkdir -p app && tar -xzf dl/*.tar.gz -C app
xattr -cr app/*.app 2>/dev/null
ls dl

echo "== opening =="
open -n app/*.app --stdout "$OUT/app-stdout.txt" --stderr "$OUT/app-stderr.txt"
for i in $(seq 1 80); do
  n=$(AX windows)
  if [ "$n" -ge 1 ] 2>/dev/null; then echo "window after about $((i / 2)) s"; break; fi
  sleep 0.5
done
sleep 6
AX front; AX bounds
echo "agreement: $(AX click '^(אני מסכים|I agree)$')"
sleep 3
echo "language: $(AX click '^עברית$')"
sleep 8
shot 1-opened
echo "tour: $(AX rclick '^(סגור|Close)$')"
sleep 3
shot 2-ready

echo "== File > Open PDF for editing =="
answer=$(AX click '^(קובץ|File)$'); echo "$answer"
sleep 1.5
shot 3-file-menu
answer=$(AX click '^(פתח PDF לעריכה|Open PDF for editing)'); echo "$answer"
sleep 4
shot 4-open-panel
AX front
keys 'keystroke "g" using {command down, shift down}'
sleep 2
keys 'keystroke "/tmp/pdf-check/test.pdf"'
sleep 1.5
shot 5-path-typed
keys 'key code 36'
sleep 2
keys 'key code 36'
echo "file chosen"
sleep 6
shot 5b-options
answer=$(AX rclick '^פתח לעריכה$'); echo "options window: $answer"

echo "== while it opens =="
prev=0
for s in 5 15 30 60 120 240; do
  sleep $([ "$s" = 5 ] && echo 5 || echo $((s - prev)))
  prev=$s
  shot "6-after-${s}s"
  echo "-- ${s} s: windows $(AX windows)"
done

echo "== the texts of the window (dialogs, messages) =="
AX dump > "$OUT/window-dump.txt"
wc -l < "$OUT/window-dump.txt"
grep -n -i -E "dialog|sheet|alert|שגיאה|error|לא ניתן|נכשל|failed|cannot|דוח|report|PDF" "$OUT/window-dump.txt" | head -60 | cut -c1-300
echo "== program output =="
tail -40 "$OUT/app-stdout.txt" "$OUT/app-stderr.txt" 2>/dev/null | cut -c1-300
echo "== processes =="
ps -Ao pcpu,rss,comm | grep -E "$APP_NAME|com.apple.WebKit" | grep -v grep
echo "== end =="
