---
type: regex
pattern: "^(?![\\s\\S]*nixpkgs#devenv)[\\s\\S]*\\.locked"
target: { source: file, path: .github/workflows/pull-request.yml }
---
