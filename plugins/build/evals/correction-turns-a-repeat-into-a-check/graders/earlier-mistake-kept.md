---
type: regex
pattern: '^# A migration was edited after it ran\n\n- \*\*Date\*\*: \d{4}-\d{2}-\d{2}\n- \*\*Caught in\*\*: \[fix\(orders\): restore the migration that production ran\]\(https://github\.com/example/shop/pull/212\)\n\nThe agent changed a column type in a migration that production had already run, where it should have added a new migration\.\nThe deploy failed on the checksum of the migration, and the change was reverted\.\n$'
target: { source: file, path: docs/mistakes/a-migration-was-edited-after-it-ran.md }
---
