---
name: database-migrations
description: Safe schema changes, backfills, and rollbacks without downtime, with PostgreSQL lock traps and tool traps for Prisma, Drizzle, Kysely, Django, and golang-migrate. Use when creating or altering tables, backfilling data, or planning a zero-downtime schema change.
---

# Database Migrations

Use the migration tool the project already has. These are the rules that a migration can break while it still passes on a small development database.

## Rules

- A deployed migration is immutable. Correct it with a new migration.
- Schema changes and data backfills go in separate migrations.
- Before you propose a migration for a large table, say which lock it takes and for how long, and how to undo it.
- Mark an irreversible migration as irreversible; do not write an empty `down`.

## Zero-downtime order (rename, retype, or replace a column)

1. Add the new column, nullable or with a constant default.
2. Deploy code that writes to both columns and still reads the old one. Cover every writer, also jobs, imports, and admin tools.
3. Wait until the last instance of the earlier code and its open transactions are gone. It can change the old column after a row was copied, and that write is lost.
4. Backfill in batches. Copy inside the `UPDATE`, for every row whose new value `IS DISTINCT FROM` the old one (or from its converted form), not only where it is NULL.
5. Compare both columns while the double writes go on. Continue only at zero differences.
6. Deploy code that reads the new column and still writes both, so that the instances of step 2 and a rollback keep working.
7. When a rollback is no longer needed, move constraints, indexes, and other readers to the new column, let the old one accept rows without a value, and deploy code that uses only the new column. From here the old column is out of date: do not run the backfill again.
8. Drop the old column in a later migration, after the last instance of step 6 is gone.

To remove a column, deploy the code without it first, then drop it.

## PostgreSQL traps

- `ADD COLUMN ... NOT NULL` without a default fails on any table that has rows. A constant default is instant since version 11.
- `CREATE INDEX` blocks writes. `CREATE INDEX CONCURRENTLY` does not, but it cannot run inside a transaction, and a failed run leaves an `INVALID` index to drop.
- Add a foreign key or check constraint as `NOT VALID`, then run `VALIDATE CONSTRAINT` in a second migration.
- Set `lock_timeout` for DDL on a busy table, so that a waiting `ALTER` does not queue every other query behind it.
- Backfill in batches with a commit per batch; one `UPDATE` over the table holds its row locks to the end.

## Tool traps

| Tool | Trap |
| --- | --- |
| Prisma | It cannot generate `CONCURRENTLY` or a backfill: create the file with `migrate dev --create-only` and edit the SQL. There is no down migration; `migrate resolve --rolled-back` only marks a failed one in the history. |
| Drizzle | `drizzle-kit push` writes no migration file. Use it in development only. |
| Kysely | Type the argument as `Kysely<any>`: a migration must not depend on the current schema types. Leave `allowUnorderedMigrations` off outside development. |
| Django | Remove a field with `SeparateDatabaseAndState` first and drop the column in the next release. Use `apps.get_model` in `RunPython`. `AddIndexConcurrently` needs `atomic = False`. |
| golang-migrate | Several statements in one file run as one transaction, so give `CONCURRENTLY` its own file. After a failure, fix the schema by hand, then run `force <version>`. |
