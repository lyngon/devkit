---
type: regex
pattern: ' plan -no-color -input=false -target=terraform_data\.orders_log_level -out=.*/tmp/live-mutation/'
target: { source: file, path: .git/forge/tofu.arguments }
---
