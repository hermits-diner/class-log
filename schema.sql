-- 수업 진도 기록장(class-log) 데이터베이스 구조
-- Supabase에 이미 적용되어 있다. 새 프로젝트에 다시 만들 때 SQL Editor에 붙여 넣어 실행한다.

-- 맡은 반
create table public.classes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 40),
  created_at timestamptz not null default now(),
  constraint classes_owner_name_key unique (owner_id, name),
  constraint classes_id_owner_key unique (id, owner_id)
);

-- 수업 진도 기록
create table public.lesson_logs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  class_id uuid not null,
  lesson_date date not null,
  progress text not null check (char_length(btrim(progress)) between 1 and 2000),
  materials text not null default '' check (char_length(materials) <= 1000),
  created_at timestamptz not null default now(),
  -- 기록의 반도 반드시 같은 사람 소유여야 함
  constraint lesson_logs_class_owner_fkey foreign key (class_id, owner_id)
    references public.classes (id, owner_id) on delete cascade
);

create index lesson_logs_owner_class_date_idx
  on public.lesson_logs (owner_id, class_id, lesson_date desc, created_at desc);

-- 행 단위 보안: 본인 것만 보고 고칠 수 있다
alter table public.classes enable row level security;
alter table public.lesson_logs enable row level security;

create policy "본인 반 조회" on public.classes for select to authenticated
  using ((select auth.uid()) = owner_id);
create policy "본인 반 추가" on public.classes for insert to authenticated
  with check ((select auth.uid()) = owner_id);
create policy "본인 반 수정" on public.classes for update to authenticated
  using ((select auth.uid()) = owner_id) with check ((select auth.uid()) = owner_id);
create policy "본인 반 삭제" on public.classes for delete to authenticated
  using ((select auth.uid()) = owner_id);

create policy "본인 기록 조회" on public.lesson_logs for select to authenticated
  using ((select auth.uid()) = owner_id);
create policy "본인 기록 추가" on public.lesson_logs for insert to authenticated
  with check ((select auth.uid()) = owner_id);
create policy "본인 기록 수정" on public.lesson_logs for update to authenticated
  using ((select auth.uid()) = owner_id) with check ((select auth.uid()) = owner_id);
create policy "본인 기록 삭제" on public.lesson_logs for delete to authenticated
  using ((select auth.uid()) = owner_id);

-- 로그인하지 않은 접근(anon)은 표 자체를 못 보게
revoke all on public.classes, public.lesson_logs from anon, public;
grant select, insert, update, delete on public.classes, public.lesson_logs to authenticated;

-- 크론이 하루 한 번 불러 데이터베이스를 깨우는 함수. 기록 표는 읽지 않는다.
create or replace function public.keep_alive()
returns timestamptz
language sql
stable
security invoker
set search_path = ''
as $$ select pg_catalog.now() $$;

revoke all on function public.keep_alive() from public;
grant execute on function public.keep_alive() to anon, authenticated;
