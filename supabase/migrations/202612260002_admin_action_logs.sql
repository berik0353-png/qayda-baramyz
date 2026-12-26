-- Журнал действий администраторов для «Қайда барамыз?»
create table if not exists public.admin_action_logs (
  id bigint generated always as identity primary key,
  actor_user_id uuid,
  action text not null,
  entity_type text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists admin_action_logs_created_at_idx
  on public.admin_action_logs (created_at desc);
create index if not exists admin_action_logs_actor_idx
  on public.admin_action_logs (actor_user_id, created_at desc);

alter table public.admin_action_logs enable row level security;

drop policy if exists "super admins read action log" on public.admin_action_logs;
create policy "super admins read action log"
  on public.admin_action_logs for select to authenticated
  using (public.qayda_is_active_super_admin());

revoke all on public.admin_action_logs from anon, authenticated;
grant select on public.admin_action_logs to authenticated;

create or replace function public.qayda_log_admin_action()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_action text;
  v_entity text;
  v_id text;
  v_details jsonb := '{}'::jsonb;
begin
  if tg_table_name = 'businesses' then
    if old.status is distinct from new.status then
      v_action := 'Изменён статус организации';
      v_entity := 'business';
      v_id := new.id::text;
      v_details := jsonb_build_object('name', new.name, 'old_status', old.status, 'new_status', new.status,
        'reason', coalesce(new.correction_reason, ''));
    else
      return new;
    end if;
  elsif tg_table_name = 'business_photos' then
    if old.status is distinct from new.status then
      v_action := 'Изменён статус фотографии';
      v_entity := 'business_photo';
      v_id := new.id::text;
      v_details := jsonb_build_object('business_id', new.business_id, 'old_status', old.status, 'new_status', new.status);
    else
      return new;
    end if;
  elsif tg_table_name = 'admins' then
    if tg_op = 'INSERT' then
      v_action := 'Назначен администратор';
      v_entity := 'admin';
      v_id := new.user_id::text;
      v_details := jsonb_build_object('new_role', new.role, 'new_active', new.is_active);
    elsif tg_op = 'DELETE' then
      v_action := 'Сняты полномочия администратора';
      v_entity := 'admin';
      v_id := old.user_id::text;
      v_details := jsonb_build_object('old_role', old.role, 'old_active', old.is_active);
    elsif old.role is distinct from new.role or old.is_active is distinct from new.is_active then
      v_action := 'Изменены права администратора';
      v_entity := 'admin';
      v_id := new.user_id::text;
      v_details := jsonb_build_object('old_role', old.role, 'new_role', new.role,
        'old_active', old.is_active, 'new_active', new.is_active);
    else
      return new;
    end if;
  else
    return new;
  end if;

  insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
  values (v_actor, v_action, v_entity, v_id, v_details);
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;
drop trigger if exists qayda_log_business_status on public.businesses;
create trigger qayda_log_business_status
after update on public.businesses
for each row execute function public.qayda_log_admin_action();

drop trigger if exists qayda_log_business_photo_status on public.business_photos;
create trigger qayda_log_business_photo_status
after update on public.business_photos
for each row execute function public.qayda_log_admin_action();

drop trigger if exists qayda_log_admin_access_changes on public.admins;
create trigger qayda_log_admin_access_changes
after insert or update or delete on public.admins
for each row execute function public.qayda_log_admin_action();
