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
2. Deploy code that writes to both columns and still reads the old one.
3. Backfill in batches. Do this after step 2, or rows written in between keep a NULL.
4. Deploy code that reads and writes only the new column.
5. Drop the old column in a later migration.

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
