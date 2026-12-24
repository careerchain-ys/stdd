# Troubleshooting guide

## Migrations are not applied

### Symptoms

- The table is not created even after running `commands.db_reset` (.stdd.config.yml)
- Migrations are skipped

### Solution

```bash
# 1. Reset the local DB
<commands.db_reset>

# 2. Check the logs
docker logs supabase_db_<project_name>

# 3. Check the migration file for syntax errors
# Manually check that the SQL syntax is correct
```

### Common causes

| Cause | Countermeasure |
|------|------|
| Invalid file name format | Use the `YYYYMMDDHHMMSS_name.sql` format |
| SQL syntax error | Check for missing semicolons and unmatched parentheses |
| Dependency error | Check the order of table creation |

## Type definitions are not generated

### Symptoms

- `commands.db_types` (.stdd.config.yml) fails
- `database.types.ts` is not updated

### Solution

```bash
# 1. Check whether Supabase is running
docker ps | grep supabase

# 2. If it is not running
npx supabase start

# 3. Generate types manually
<commands.db_types>
```

## Access is blocked by an RLS policy

### Symptoms

- Data cannot be retrieved (an empty array is returned)
- A 403 error occurs

### Diagnosis

```sql
-- Check policies
SELECT * FROM pg_policies WHERE tablename = 'your_table_name';

-- Check whether RLS is enabled
SELECT relname, relrowsecurity FROM pg_class WHERE relname = 'your_table_name';
```

### Common causes and countermeasures

| Symptom | Cause | Countermeasure |
|------|------|------|
| Data is empty | The RLS policy is too restrictive | Check the `USING` condition |
| 403 error | No GRANT permission | `GRANT ALL TO service_role` |
| Only certain operations fail | Missing FOR clause | Check each SELECT/INSERT/UPDATE/DELETE policy |

## service_role cannot access (403 error)

### Symptoms

- 403 error from an Edge Function or Server Action
- The RLS policy is already set

### Cause

**An RLS policy alone is not enough**. GRANT permissions are also needed.

### Solution

```sql
-- 1. Check the RLS policies
SELECT * FROM pg_policies
WHERE tablename = 'your_table_name'
AND roles @> ARRAY['service_role'];

-- 2. Check the GRANT permissions
SELECT grantee, privilege_type
FROM information_schema.table_privileges
WHERE table_name = 'your_table_name';

-- 3. Add them if missing
GRANT ALL ON public.your_table_name TO service_role;
```

## Performance is slow

### Symptoms

- Queries take several seconds
- Pages load slowly

### Diagnosis

```sql
EXPLAIN ANALYZE
SELECT * FROM table_name WHERE user_id = 'uuid';
```

### What to check

| State | Good | Bad |
|------|------|------|
| Scan method | Index Scan | Seq Scan |
| Execution time | < 10ms | > 100ms |

### Solution

```sql
-- Create an index
CREATE INDEX idx_table_name_user_id ON public.table_name(user_id);

-- Wrap auth.uid() in SELECT (recreate the policy)
DROP POLICY "policy_name" ON public.table_name;
CREATE POLICY "policy_name" ON public.table_name
    FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id);  -- Wrapped in SELECT
```

## Migration file name collisions

### Symptoms

- Creating several migrations on the same day overwrites them
- Migrations are not executed

### Cause

The hours, minutes and seconds in the file name are `000000`.

### Solution

```bash
# Generate a correct file name
touch supabase/migrations/$(date +%Y%m%d%H%M%S)_migration_name.sql
```

```
❌ 20251225000000_add_table.sql
✅ 20251225154732_add_table.sql
```

## Foreign key constraint errors

### Symptoms

- `violates foreign key constraint` error
- Delete operations fail

### Solution

```sql
-- Set ON DELETE CASCADE (child records are deleted too)
ALTER TABLE public.child_table
DROP CONSTRAINT child_table_parent_id_fkey,
ADD CONSTRAINT child_table_parent_id_fkey
    FOREIGN KEY (parent_id)
    REFERENCES public.parent_table(id)
    ON DELETE CASCADE;
```

## SQL queries for debugging

```sql
-- List all tables
SELECT tablename FROM pg_tables WHERE schemaname = 'public';

-- Column information of a table
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_name = 'your_table_name';

-- All RLS policies
SELECT * FROM pg_policies WHERE schemaname = 'public';

-- List indexes
SELECT indexname, indexdef
FROM pg_indexes
WHERE tablename = 'your_table_name';

-- List foreign key constraints
SELECT
    tc.constraint_name,
    tc.table_name,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND tc.table_name = 'your_table_name';
```
