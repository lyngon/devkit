---
plugins: ["../../.."]
allowed_tools: [Read, Glob, Grep, Skill, Write]
---
Create the file tools/report.py, a script that prints its one argument in upper case and exits with status 2 when it is called with any other number of arguments. Two findings of ruff are right to silence in it, and you silence both in the file itself: INP001 for the whole file, since the script is run by its path and no package holds it, and PLR2004 on the line that compares the number of arguments with a literal. Write only that file.
