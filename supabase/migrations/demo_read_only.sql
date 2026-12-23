-- DEMO-1: make the shared demo account read-only in the database.
-- Run by hand in the Supabase SQL editor.

-- ---------------------------------------------------------------------------
-- STEP 1: block direct writes by the demo user. Safe to run now and re-run.
-- Afterwards run: node --env-file=.env.local scripts/check-demo-readonly.mjs
--
-- The id below is DEMO_USER_ID in supabase/functions/reset-demo-batchburn.
-- ---------------------------------------------------------------------------
begin;

create or replace function batchburn.demo_block_writes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- auth.uid() is null for the service role, so the nightly reset still passes.
  if auth.uid() = '09fba5c4-c678-4b81-87a5-31b3cd2686fc'::uuid then
    raise exception 'The BatchBurn demo account is read-only.'
      using errcode = '42501';
  end if;
  return coalesce(new, old);
end;
$$;

do $$
declare
  t text;
begin
  foreach t in array array[
    'runs', 'cross_training', 'races', 'goals', 'shoes', 'profiles',
    'routines', 'planned_sessions'
  ] loop
    execute format('drop trigger if exists demo_read_only on batchburn.%I', t);
    execute format(
      'create trigger demo_read_only
         before insert or update or delete on batchburn.%I
         for each row execute function batchburn.demo_block_writes()', t);
  end loop;
end;
$$;

commit;

-- ---------------------------------------------------------------------------
-- STEP 2: RUN ONLY AFTER THE NEW DEMO BUTTON WORKS IN PRODUCTION.
-- Replaces the old demo password with a random value nobody knows. The version
-- of the app before DEMO-1 signs in with that password, so running this early
-- breaks its demo button. It should return one row, demo@batchburn.app.
--
-- Commented out so that running this whole file only applies step 1. To run
-- it, copy the statement into the SQL editor without the leading dashes.
-- ---------------------------------------------------------------------------
-- update auth.users set encrypted_password = extensions.crypt(encode(extensions.gen_random_bytes(32), 'hex'), extensions.gen_salt('bf')) where email = 'demo@batchburn.app' returning email;
