# Table creation template

## Basic template (for copying)

```sql
-- ===========================================
-- Table: table_name
-- Description: [description of the table]
-- ===========================================

-- 1. Create the table
CREATE TABLE IF NOT EXISTS public.table_name (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),

    -- Business columns
    field1 TEXT NOT NULL,
    field2 INTEGER,
    field3 JSONB DEFAULT '{}'::jsonb
);

-- 2. Create indexes (RLS performance optimization)
CREATE INDEX idx_table_name_user_id ON public.table_name USING btree (user_id);
CREATE INDEX idx_table_name_created_at ON public.table_name USING btree (created_at DESC);

-- 3. Enable RLS
ALTER TABLE public.table_name ENABLE ROW LEVEL SECURITY;

-- 4. RLS policies for authenticated users (performance-optimized)
CREATE POLICY "Users can view their own data" ON public.table_name
    FOR SELECT
    TO authenticated
    USING ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can insert their own data" ON public.table_name
    FOR INSERT
    TO authenticated
    WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can update their own data" ON public.table_name
    FOR UPDATE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can delete their own data" ON public.table_name
    FOR DELETE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id);

-- 5. Policy for service_role (for the Admin API)
CREATE POLICY "Service role full access to table_name" ON public.table_name
    FOR ALL
    TO service_role
    USING (true)
    WITH CHECK (true);

-- 6. Grant privileges to service_role (important)
GRANT ALL ON public.table_name TO service_role;
```

## Column addition template

```sql
-- Add a column: [description of the column]
ALTER TABLE public.table_name
ADD COLUMN new_column TEXT;

-- To add a NOT NULL column (handles existing rows)
ALTER TABLE public.table_name
ADD COLUMN new_column TEXT DEFAULT '' NOT NULL;

-- If an index is needed
CREATE INDEX idx_table_name_new_column ON public.table_name(new_column);
```

## Table with foreign key constraints

```sql
CREATE TABLE IF NOT EXISTS public.child_table (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_id UUID NOT NULL REFERENCES public.parent_table(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Composite index
CREATE INDEX idx_child_table_parent_user
    ON public.child_table USING btree (parent_id, user_id);
```

## Enum table

```sql
-- Create the enum type
CREATE TYPE public.status_type AS ENUM ('pending', 'active', 'completed', 'cancelled');

-- Use it in a table
CREATE TABLE IF NOT EXISTS public.tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status public.status_type DEFAULT 'pending',
    created_at TIMESTAMPTZ DEFAULT NOW()
);
```

## Indexes on JSONB columns

```sql
-- GIN index (for JSONB searches)
CREATE INDEX idx_table_name_metadata ON public.table_name USING gin (metadata);

-- Index on a specific key
CREATE INDEX idx_table_name_metadata_key
    ON public.table_name ((metadata->>'specific_key'));
```

## Trigger that updates the updated-at timestamp

```sql
-- Create the function (skip if it already exists)
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create the trigger
CREATE TRIGGER update_table_name_updated_at
    BEFORE UPDATE ON public.table_name
    FOR EACH ROW
    EXECUTE FUNCTION public.update_updated_at_column();
```

## Checklist

After creating the table:

```
□ CREATE TABLE succeeded
□ The indexes exist
□ RLS is enabled
□ There are SELECT/INSERT/UPDATE/DELETE policies
□ There is a service_role policy
□ There is a GRANT ALL TO service_role
□ `commands.db_reset` (.stdd.config.yml) finishes without errors
□ `commands.db_types` (.stdd.config.yml) generates the types
```
