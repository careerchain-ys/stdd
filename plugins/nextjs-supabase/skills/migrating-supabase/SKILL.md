---
name: migrating-supabase
description: |-
  Comprehensive guide to creating, running and fixing Supabase migrations. Provides best practices for creating tables, adding and changing columns (ALTER TABLE), RLS policy design, permissions (GRANT) and performance optimization. Also covers rollback and fixes when a migration fails.
when_to_use: |-
  When working on the database of a Supabase project: "migration", "create table", "add column", "ALTER TABLE", "RLS", "Row Level Security", "Supabase", "database design", "permissions", "GRANT", "fix RLS policy", "403 error", 「マイグレーション」「テーブル作成」「カラム追加」「データベース」「DB設計」「権限設定」「RLSポリシー修正」「403エラー」.
allowed-tools: Read, Write, Edit, Bash, Grep, Glob
---

# Supabase Migration Skill

A guide to creating, running and fixing Supabase migrations in the target project.

## Quick Start

### Create a new table

```bash
# Run in the directory that contains supabase/.
# Include the current hours, minutes and seconds in the file name (000000 collides)
touch supabase/migrations/$(date +%Y%m%d%H%M%S)_add_table_name.sql
```

Follow the [table creation template](templates/table-creation.md) and write all of the following (a missing policy or GRANT causes a 403 error):

1. CREATE TABLE
2. Create indexes (columns used in RLS)
3. Enable RLS
4. Policies for authenticated users
5. Policy for service_role
6. GRANT ALL TO service_role

### Change an existing table

```bash
touch supabase/migrations/$(date +%Y%m%d%H%M%S)_alter_table_name.sql
```

→ See [Adding and changing columns](#adding-and-changing-columns-alter-table)

### Test locally

```bash
# The actual commands follow .stdd.config.yml
<commands.db_reset>   # Re-run migrations (DB reset)
<commands.db_types>   # Regenerate type definitions (for all apps[])
```

## Main commands

The actual commands follow `commands.*` in `.stdd.config.yml`.

| Purpose | config key |
|------|------------|
| DB reset (re-run migration + seed) | `commands.db_reset` |
| Generate TypeScript type definitions (for all apps[]) | `commands.db_types` |

For other project-specific commands, such as starting/stopping the local environment or full setup (start + type generation), refer to each project's npm scripts etc.

## File naming rules

**Include hours, minutes and seconds** (000000 causes file name collisions):

```
20251225103045_add_user_preferences.sql   -- OK
20251225000000_add_user_preferences.sql   -- NG: collides
```

**Prefixes**:
- `add_`: add tables/columns
- `update_`: change columns/types
- `alter_`: change table structure
- `create_`: create indexes/functions
- `fix_`: fix RLS policies/bugs
- `drop_`: deletions

## New table checklist

```
□ 1. CREATE TABLE (consider id, user_id, created_at, updated_at, deleted_at)
□ 2. Create indexes on columns used in RLS
□ 3. ENABLE ROW LEVEL SECURITY
□ 4. Create RLS policies for authenticated users
□ 5. Create an RLS policy for service_role
□ 6. GRANT ALL ON ... TO service_role (forgetting it causes a 403 error)
□ 7. `commands.db_reset` (.stdd.config.yml) runs without errors
□ 8. `commands.db_types` (.stdd.config.yml) generates the types
```

See the [table creation template](templates/table-creation.md) for details.

## Adding and changing columns (ALTER TABLE)

Change patterns that occur often in projects:

### Add a column

```sql
-- Add a nullable column (no effect on existing data)
ALTER TABLE public.table_name ADD COLUMN new_column TEXT;

-- Add a NOT NULL column (existing rows get the default value)
ALTER TABLE public.table_name ADD COLUMN new_column TEXT DEFAULT '' NOT NULL;
```

### Rename a column

```sql
ALTER TABLE public.table_name RENAME COLUMN old_name TO new_name;
```

### Change a column type

```sql
ALTER TABLE public.table_name ALTER COLUMN column_name TYPE VARCHAR(20);
```

### Drop a column

```sql
ALTER TABLE public.table_name DROP COLUMN column_name;
```

### Checklist after ALTER

```
□ Migrations succeed with `commands.db_reset` (.stdd.config.yml)
□ `commands.db_types` (.stdd.config.yml) updates the type definitions
□ Update the Entity types in domain/models/
□ Update the CRUD functions in domain/repository/
□ Check related Server Actions and components
□ Type check with `commands.typecheck` (.stdd.config.yml)
```

## RLS policy design

### Basic pattern: user-owned data

Users access only their own data (users, careers, skills, etc.):

```sql
-- SELECT: own data that is not soft-deleted
CREATE POLICY "Users can view own data" ON public.table_name
    FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id AND deleted_at IS NULL);

-- INSERT/UPDATE/DELETE: own data only
CREATE POLICY "Users can insert own data" ON public.table_name
    FOR INSERT TO authenticated
    WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can update own data" ON public.table_name
    FOR UPDATE TO authenticated
    USING ((SELECT auth.uid()) = user_id AND deleted_at IS NULL)
    WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can delete own data" ON public.table_name
    FOR DELETE TO authenticated
    USING ((SELECT auth.uid()) = user_id AND deleted_at IS NULL);
```

### Public read pattern

All users can read, but only service_role can change (agents, opportunities, etc.):

```sql
-- Authenticated users can only read
CREATE POLICY "Authenticated users can view" ON public.table_name
    FOR SELECT TO authenticated
    USING (deleted_at IS NULL);

-- Only service_role has full access
CREATE POLICY "Service role can manage" ON public.table_name
    FOR ALL TO service_role
    USING (true) WITH CHECK (true);
```

### Fixing an RLS policy (DROP + CREATE)

To change an existing policy, use the **DROP→CREATE** pattern, not ALTER POLICY:

```sql
-- Drop the old policy
DROP POLICY IF EXISTS "Old policy name" ON public.table_name;

-- Create the new policy
CREATE POLICY "New policy name" ON public.table_name
    FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id AND deleted_at IS NULL);
```

### Three principles of RLS performance

1. **Wrap `auth.uid()` as `(SELECT auth.uid())`** — the per-row function call is cached, 10-50 times faster
2. **Columns used in RLS require an index** — Seq Scan becomes Index Scan, over 100 times faster
3. **Filter on the client side too** — add `.eq('user_id', userId)` explicitly

See the [RLS performance optimization guide](guides/rls-optimization.md) for details.

## service_role and GRANT permissions

Access with service_role through the REST API (Edge Function, Server Action) needs **both an RLS policy and GRANT permissions**. Having only one causes a 403 error:

```sql
-- 1. RLS policy (access control rules)
CREATE POLICY "Service role full access" ON public.table_name
    FOR ALL TO service_role USING (true) WITH CHECK (true);

-- 2. GRANT permissions (the permission to operate on the table itself)
GRANT ALL ON public.table_name TO service_role;
```

## When a migration fails

### Failure in the local environment

Locally, `commands.db_reset` (.stdd.config.yml) recreates the whole DB, so fix the SQL and run it again:

```bash
# 1. Fix the SQL error in the migration file
# 2. Reset and reapply (the actual command follows .stdd.config.yml)
<commands.db_reset>
```

### Failure in production/STG

A migration already applied to production cannot be edited directly. Fix it with a **new migration file**:

```bash
# Create a migration for the fix
touch supabase/migrations/$(date +%Y%m%d%H%M%S)_fix_previous_migration.sql
```

```sql
-- Example: drop a column added by mistake
ALTER TABLE public.table_name DROP COLUMN IF EXISTS wrong_column;

-- Example: fix a wrong RLS policy
DROP POLICY IF EXISTS "Wrong policy" ON public.table_name;
CREATE POLICY "Correct policy" ON public.table_name
    FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id AND deleted_at IS NULL);
```

### How to debug

```sql
-- Check RLS policies
SELECT * FROM pg_policies WHERE tablename = 'your_table_name';

-- Check whether RLS is enabled
SELECT relname, relrowsecurity FROM pg_class WHERE relname = 'your_table_name';

-- Check GRANT permissions
SELECT grantee, privilege_type
FROM information_schema.table_privileges
WHERE table_name = 'your_table_name';
```

See the [troubleshooting guide](guides/troubleshooting.md) for details.

## Entity and Repository update checklist

After a DB change, update the application code too:

```
□ Update the Entity in domain/models/XXX.ts
□ Update the createXXX function in domain/repository/XXX.ts
□ Update the updateXXX function in domain/repository/XXX.ts
□ Check related Server Actions
□ Type check with `commands.typecheck` (.stdd.config.yml)
```

## Reference files

| Reference | When to read |
|--------|--------------|
| [Table creation template](templates/table-creation.md) | When creating a new table |
| [RLS performance optimization](guides/rls-optimization.md) | When designing RLS policies or facing performance problems |
| [Troubleshooting](guides/troubleshooting.md) | When an error occurs |

## When NOT to Use This Skill

- **Only reading data**: running SQL queries (no migration needed)
- **Only changing application code**: no DB change involved
- **Only fixing type definitions**: generated automatically by `commands.db_types` (.stdd.config.yml)

## Common mistakes

| Mistake | Effect | Countermeasure |
|------|------|------|
| Forgetting to create an index | RLS is slow | Create indexes on columns used in RLS |
| Using `auth.uid()` directly | Performance degradation | Wrap as `(SELECT auth.uid())` |
| Forgetting GRANT for service_role | 403 error | Set **both** it and the RLS policy |
| Hours, minutes and seconds are 000000 | File name collision | Use `$(date +%Y%m%d%H%M%S)` |
| Missing deleted_at condition | Soft-deleted data is visible | Add `deleted_at IS NULL` to the SELECT policy |
| Editing a production migration directly | Applied files cannot be changed | Create a new fix migration |
