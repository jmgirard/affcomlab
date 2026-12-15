#!/bin/sh
# Build people/staff/girard_cv.pdf from cv/cv.yml and publications.bib.
# Runs before every site render (pre-render in _quarto.yml).
set -e
cd "$(dirname "$0")/.."
quarto pandoc /dev/null -f markdown -t typst \
  --metadata-file cv/cv.yml --lua-filter cv/cv.lua -o cv/_cv.typ
quarto typst compile --font-path cv/fonts cv/_cv.typ people/staff/girard_cv.pdf
if [ -d docs/people/staff ]; then cp people/staff/girard_cv.pdf docs/people/staff/; fi
