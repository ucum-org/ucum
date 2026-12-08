#!/bin/bash
# 1. Extract both HTML bodies from Git
git show main:ucum.html > /tmp/ucum-main.html
git show release/2.3:ucum.html > /tmp/ucum-2.3.html

python3 -c '
import re
for name in ("ucum-main", "ucum-2.3"):
    html = open(f"/tmp/{name}.html", encoding="utf-8").read()
    m = re.search(r"<body[^>]*>(.*)</body>", html, re.S | re.I)
    open(f"/tmp/{name}-body.html", "w", encoding="utf-8").write(m.group(1) if m else html)
'

# 2. Generate rendered HTML diff (<ins> and <del> tags) via npx
npx -p node-htmldiff htmldiff /tmp/ucum-main-body.html /tmp/ucum-2.3-body.html /tmp/ucum-diff-body.html

# 3. Re-wrap in release/2.3 head + inject red/green diff CSS (pure static CSS, no JS)
python3 -c '
import re
base = open("/tmp/ucum-2.3.html", encoding="utf-8").read()
diff_body = open("/tmp/ucum-diff-body.html", encoding="utf-8").read()
css = """<style>
  ins { background-color: #d4fcbc; text-decoration: none; padding: 0 2px; }
  del { background-color: #fbb6c2; text-decoration: line-through; padding: 0 2px; }
  ins *, del * { background-color: inherit; }
</style>
</head>"""
out = re.sub(r"</head>", lambda _: css, base, count=1, flags=re.I)
out = re.sub(r"(<body[^>]*>).*(</body>)", lambda m: m.group(1) + diff_body + m.group(2), out, count=1, flags=re.S | re.I)
open("ucum-rendered-diff.html", "w", encoding="utf-8").write(out)
'
