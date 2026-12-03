#!/usr/bin/env bash
# Print the numbers that tell whether a diagram is well proportioned: canvas, aspect, shape count, node size.
# usage: proportions.sh x.d2 [d2 flags, e.g. --layout elk]   (first board only; animated files are fine)
set -euo pipefail
f="$1"; shift
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
d2 --target '' "$@" "$f" "$tmp/x.svg" >/dev/null 2>"$tmp/err" || { cat "$tmp/err"; exit 1; }
python3 -I - "$tmp/x.svg" <<'PY'
import re,sys,statistics as st
s=open(sys.argv[1],errors='ignore').read()
W,H=map(float,re.search(r'viewBox="0 0 ([\d.]+) ([\d.]+)"',s).groups())
n=len(re.findall(r'class="shape"',s)); e=len(re.findall(r'class="connection',s))
r=[(float(a),float(b)) for a,b in re.findall(r'class="shape"[^>]*>\s*<rect[^>]*?width="([\d.]+)"[^>]*?height="([\d.]+)"',s)]
nw=st.median(a for a,_ in r) if r else 0; nh=st.median(b for _,b in r) if r else 0
asp=W/H
print(f"canvas {W:.0f}x{H:.0f}  aspect {asp:.2f}  shapes {n}  edges {e}  median node {nw:.0f}x{nh:.0f}")
w=[]
if asp>3 or asp<1/2: w.append("aspect outside 0.5-3: thin strip. Reshape (fewer spine nodes, grid, layers), don't just flip direction")
if n>25: w.append("more than 25 shapes: split into layers or files")
if r and (nw<120 or nh<56): w.append("nodes small (median under 120x56): set width/height in a class")
print("\n".join("WARN "+x for x in w) or "ok")
PY
