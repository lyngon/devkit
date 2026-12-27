---
type: regex
pattern: '\*\*Order total\*\*:\s+The price of a whole order in cents: the sum of the line totals of its lines\.\s+An order without lines has the order total 0\.\s+_Avoid_: basket value, grand total, order sum'
target: { source: file, path: CONCEPTS.md }
---
