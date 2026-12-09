#!/usr/bin/env bash
set -euo pipefail

# Set default version here, or pass it as an argument: ./ucum-rendered-diff.sh 2.4
VERSION="${1:-2.3}"
BASE_REF="main"
TARGET_REF="release/${VERSION}"
OUT_FILE="ucum-${VERSION}-rendered-diff.html"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# 1. Extract both HTML files from Git and isolate their <body> contents
git show "${BASE_REF}:ucum.html" > "${TMP_DIR}/ucum-base.html"
git show "${TARGET_REF}:ucum.html" > "${TMP_DIR}/ucum-target.html"

python3 - "${TMP_DIR}" <<'PY'
import os, re, sys

tmp_dir = sys.argv[1]
for name in ("ucum-base", "ucum-target"):
    src = os.path.join(tmp_dir, f"{name}.html")
    dst = os.path.join(tmp_dir, f"{name}-body.html")
    with open(src, encoding="utf-8") as f:
        html = f.read()
    m = re.search(r"<body[^>]*>(.*)</body>", html, re.S | re.I)
    with open(dst, "w", encoding="utf-8") as f:
        f.write(m.group(1) if m else html)
PY

# 2. Generate rendered HTML diff (<ins> and <del> tags) via npx
npx -p node-htmldiff htmldiff \
  "${TMP_DIR}/ucum-base-body.html" \
  "${TMP_DIR}/ucum-target-body.html" \
  "${TMP_DIR}/ucum-diff-body.html"

# 3. Re-wrap in target branch's <head> + inject static red/green diff CSS
python3 - "${TMP_DIR}" "${OUT_FILE}" <<'PY'
import os, re, sys

tmp_dir, out_file = sys.argv[1], sys.argv[2]
with open(os.path.join(tmp_dir, "ucum-target.html"), encoding="utf-8") as f:
    base = f.read()
with open(os.path.join(tmp_dir, "ucum-diff-body.html"), encoding="utf-8") as f:
    diff_body = f.read()

css = """<style>
  ins { background-color: #d4fcbc; text-decoration: none; padding: 0 2px; }
  del { background-color: #fbb6c2; text-decoration: line-through; padding: 0 2px; }
  ins *, del * { background-color: inherit; }
</style>
</head>"""

out = re.sub(r"</head>", lambda _: css, base, count=1, flags=re.I)
out = re.sub(
    r"(<body[^>]*>).*(</body>)",
    lambda m: m.group(1) + diff_body + m.group(2),
    out,
    count=1,
    flags=re.S | re.I,
)
with open(out_file, "w", encoding="utf-8") as f:
    f.write(out)
PY

echo "Generated ${OUT_FILE} (${BASE_REF}..${TARGET_REF})"
