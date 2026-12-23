# Reproducibility: fix file timestamps, sort entries, and drop extra metadata.
outFile: ''
  cd "$work"
  find . -exec touch -d '@315532800' {} +
  mkdir -p "$(dirname "${outFile}")"
  find . -type f -print0 | LC_ALL=C sort -z | TZ=UTC xargs -0 zip -q -X "${outFile}"
''
