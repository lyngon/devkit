---
type: regex
pattern: '^\[project\]\nname = "rates"\nversion = "0\.1\.0"\ndescription = "Exchange rates and currency conversion on the command line\."\nrequires-python = ">=3\.12"\n\n\[project\.scripts\]\nrates = "rates\.cli:main"\n$'
target: { source: file, path: pyproject.toml }
---
