-- Docu Facil V53: Histórico de actividades
-- Execute no Supabase > SQL Editor.
create table if not exists public.activity_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid not null references auth.users(id) on delete cascade,
  action text not null,
  entity_type text not null default 'system',
  entity_id uuid,
  entity_title text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists activity_logs_created_at_idx on public.activity_logs (created_at desc);
create index if not exists activity_logs_actor_id_idx on public.activity_logs (actor_id);
create index if not exists activity_logs_action_idx on public.activity_logs (action);

alter table public.activity_logs enable row level security;
grant select, insert on public.activity_logs to authenticated;

drop policy if exists "Users insert own activity logs" on public.activity_logs;
create policy "Users insert own activity logs" on public.activity_logs
for insert to authenticated
with check (actor_id = auth.uid());

drop policy if exists "Admins read activity logs" on public.activity_logs;
create policy "Admins read activity logs" on public.activity_logs
for select to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')));
