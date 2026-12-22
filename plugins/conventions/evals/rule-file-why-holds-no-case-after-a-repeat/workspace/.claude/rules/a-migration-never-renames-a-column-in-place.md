# A migration never renames a column in place

A migration never renames a column in place.
It adds the new column, copies the data and drops the old column in a later release.

Why: in pull request 41 a migration renamed `orders.qty` to `orders.quantity` while the old release still ran, and every write of that release failed for nine minutes, and nothing fails when a migration renames a column in place.
