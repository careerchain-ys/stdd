# RLS performance optimization guide

## Overview

RLS (Row Level Security) is a powerful security feature, but without proper optimization it seriously affects performance. This guide explains six optimization techniques.

## 1. Create indexes on RLS columns

Create indexes on the columns used in RLS policies. This has the largest effect of the 6 techniques.

```sql
-- When filtering by user_id
CREATE INDEX idx_table_user_id ON public.table USING btree (user_id);
```

### Effect

| Condition | Performance |
|------|--------------|
| Without index | Seq Scan (full table scan) |
| With index | Index Scan (over 100 times faster) |

### How to check

```sql
EXPLAIN ANALYZE
SELECT * FROM table_name WHERE user_id = 'your-user-id';
```

If **Index Scan** is shown, the query is optimized.

## 2. Wrap functions in SELECT (query caching)

**NG (function called for each row)**:
```sql
USING (auth.uid() = user_id)
```

**OK (cached)**:
```sql
USING ((SELECT auth.uid()) = user_id)
```

### Why it works

- Using `auth.uid()` directly: the function is called when each row is evaluated
- Wrapping as `(SELECT auth.uid())`: evaluated once and cached

### Effect

Expect a 10-50 times performance improvement.

## 3. Explicit filtering on the client side

Do not rely on RLS alone; **filter explicitly** on the client side too:

```typescript
// Example in TypeScript
const { data } = await supabase
  .from('table_name')
  .select('*')
  .eq('user_id', userId); // Add an explicit filter
```

### Why it works

- The query planner can choose a more efficient execution plan
- Data is narrowed down before the RLS policy is evaluated

### Effect

Expect a 2-5 times performance improvement.

## 4. Bypass RLS with a Security Definer function

Avoid multi-stage RLS evaluation on JOIN:

```sql
CREATE OR REPLACE FUNCTION get_user_team_data(p_user_id UUID)
RETURNS TABLE (team_id UUID, team_name TEXT)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT t.id, t.name
    FROM teams t
    INNER JOIN team_users tu ON t.id = tu.team_id
    WHERE tu.user_id = p_user_id;
END;
$$;
```

### Cautions

- `SECURITY DEFINER` runs with the permissions of the function owner
- Validate input values, because there is a security risk
- Prevent search path attacks with `SET search_path = public`

## 5. Optimize JOIN logic

**NG (function called directly in the subquery)**:
```sql
USING (team_id IN (SELECT team_id FROM team_user WHERE user_id = auth.uid()))
```

**OK (wrapped in SELECT)**:
```sql
USING (team_id IN (
    SELECT team_id
    FROM team_user
    WHERE user_id = (SELECT auth.uid())
))
```

## 6. Role-based access control

Specify the role explicitly with the TO clause:

```sql
CREATE POLICY "Authenticated users only" ON public.table_name
    FOR SELECT
    TO authenticated  -- Specify the role explicitly
    USING ((SELECT auth.uid()) = user_id);
```

### Why it works

- Specifying the role skips evaluation for roles that do not match
- Avoids unnecessary policy evaluation on access with the `anon` role

## How to benchmark performance

### Test steps

```sql
-- SET LOCAL works only inside a transaction
BEGIN;

-- Performance with RLS enabled (run as a signed-in user)
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub": "uuid", "role": "authenticated"}';
EXPLAIN ANALYZE
SELECT * FROM table_name WHERE user_id = 'uuid';

-- Performance with RLS disabled (for comparison)
SET LOCAL ROLE postgres;
EXPLAIN ANALYZE
SELECT * FROM table_name WHERE user_id = 'uuid';

ROLLBACK;
```

### What to check

| Item | Good | Bad |
|------|---------|---------|
| Scan method | Index Scan | Seq Scan |
| Execution time | < 10ms | > 100ms |
| Row count | Rows after filtering | All rows |

## Optimization checklist

```
□ Columns used in RLS have indexes
□ auth.uid() is wrapped as (SELECT auth.uid())
□ Explicit filters are added on the client side
□ Considered a Security Definer function when there are many JOINs
□ Roles are specified explicitly with the TO clause
□ Confirmed Index Scan with EXPLAIN ANALYZE
```

## Reference links

- [Supabase RLS Performance Discussion](https://github.com/orgs/supabase/discussions/14576)
- PostgreSQL EXPLAIN Documentation
