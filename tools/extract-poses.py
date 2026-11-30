#!/usr/bin/env python3
"""Extract the 10 Mochi poses from the design's Logo.dc.html into Resources/Svg/pose-<name>.svg.
Usage: tools/extract-poses.py <path to Logo.dc.html>"""
import re, sys, pathlib
src = pathlib.Path(sys.argv[1]).read_text()
out = pathlib.Path(__file__).resolve().parent.parent / "Resources" / "Svg"
out.mkdir(parents=True, exist_ok=True)
n = 0
for line in src.splitlines():
    m = re.match(r'(<g [^>]*?) style="display: \{\{d_(\w+)\}\}">(.*)</g>\s*$', line)
    if not m:
        continue
    head, name, body = m.groups()
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 280 240">{head}>{body}</g></svg>\n'
    (out / f"pose-{name}.svg").write_text(svg)
    n += 1
print("poses:", n)
