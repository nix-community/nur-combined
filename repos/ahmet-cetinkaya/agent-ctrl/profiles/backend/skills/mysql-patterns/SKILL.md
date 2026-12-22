---
name: mysql-patterns
description: MySQL and MariaDB schema, query, indexing, transaction, replication, and connection-pool patterns for production backends. Use when designing MySQL or MariaDB tables, reviewing large-table migrations, or debugging slow queries, lock waits, or deadlocks.
---

# MySQL and MariaDB

Check the engine and version first (`SELECT VERSION();`). The two have diverged, and most mistakes come from using one engine's syntax on the other.

## Where they differ

| Topic | MySQL | MariaDB |
| --- | --- | --- |
| Upsert reference | `VALUES (...) AS new ... = new.col`; `VALUES(col)` is deprecated | `VALUES(col)`; also the form for a mixed fleet |
| Replica status | `SHOW REPLICA STATUS` | `SHOW REPLICA STATUS` or the older `SHOW SLAVE STATUS` |

## Schema defaults

- `utf8mb4`, never `utf8`/`utf8mb3`.
- `BIGINT UNSIGNED` surrogate keys; UUIDs as `BINARY(16)`, not `VARCHAR(36)`, on a hot table.
- `DECIMAL` for money. `DATETIME` holds no time zone, so the application writes UTC.
- A lookup table or a constrained `VARCHAR` when the set of values changes; altering an `ENUM` is a migration.
- Expose a JSON path that you filter on as a generated column with an index. Keep ownership, tenancy, and foreign keys relational.

## Queries and locks

- Composite index order: equality columns first, then the range or sort column.
- Use keyset pagination (`WHERE (created_at, id) < (?, ?)`) with a matching index instead of a deep `OFFSET`.
- Lock rows in the same order on every code path, and index the predicates of `UPDATE`, `DELETE`, and locking reads.
- On a deadlock, roll back and retry the whole transaction, a limited number of times. Read `SHOW ENGINE INNODB STATUS\G` at once; the next deadlock overwrites it.
- Use `FOR UPDATE SKIP LOCKED` only to claim jobs from a queue. It returns an inconsistent view, so never use it for balances or integrity checks.
- `EXPLAIN ANALYZE` runs the statement. Do not use it for a write or an expensive query on production.

## Operations

- Recycle pooled connections below the server `wait_timeout` (for example 240 s against 300 s) and keep pre-ping on.
- Do not read from a replica right after a write, or for permissions, checkout, or idempotency keys.
- Give the application user only DML on its own schema, over TLS. Use a separate user for migrations. Change users with `CREATE USER` and `ALTER USER`, not with DML on `mysql.user`.

## Review output

State the engine and version you assumed, the highest-risk lock, correctness, and security issues, the exact SQL for the safe path, and how to validate it (`EXPLAIN`, a migration dry run, rollback criteria). For rollout order, see `database-migrations`.
