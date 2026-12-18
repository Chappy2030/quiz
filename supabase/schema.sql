-- Quiz Thing (quiz.chappy.fish): one row per account holding the seen-question history as jsonb.
-- Shares the Money Thing login and project. Run once in the Supabase SQL editor. Safe to re-run.
-- Needs private.required_aal() from Money Thing's schema.sql (already in the project).

create table if not exists public.quiz_state (
  user_id    uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  data       jsonb not null check (jsonb_typeof(data) = 'object' and pg_column_size(data) < 5000000),
  updated_at timestamptz not null default now()
);

alter table public.quiz_state enable row level security;
alter table public.quiz_state force row level security;

revoke all on public.quiz_state from anon, authenticated;
grant select, insert, update, delete on public.quiz_state to authenticated;

drop policy if exists "read own quiz"   on public.quiz_state;
drop policy if exists "create own quiz" on public.quiz_state;
drop policy if exists "update own quiz" on public.quiz_state;
drop policy if exists "delete own quiz" on public.quiz_state;
drop policy if exists "quiz needs 2-step when enrolled" on public.quiz_state;

create policy "read own quiz"   on public.quiz_state for select to authenticated using ((select auth.uid()) = user_id);
create policy "create own quiz" on public.quiz_state for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "update own quiz" on public.quiz_state for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "delete own quiz" on public.quiz_state for delete to authenticated using ((select auth.uid()) = user_id);

create policy "quiz needs 2-step when enrolled" on public.quiz_state
  as restrictive for all to authenticated
  using (array[(select auth.jwt() ->> 'aal')] <@ (select private.required_aal()))
  with check (array[(select auth.jwt() ->> 'aal')] <@ (select private.required_aal()));

create or replace function public.quiz_touch() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists quiz_touch on public.quiz_state;
create trigger quiz_touch before insert or update on public.quiz_state
  for each row execute function public.quiz_touch();
