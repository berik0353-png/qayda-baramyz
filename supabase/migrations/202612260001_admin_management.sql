-- Qayda Baramyz: безопасное управление администраторами
-- Применить один раз в Supabase SQL Editor после проверки резервной копии.

alter table public.admins
  add column if not exists is_active boolean not null default true,
  add column if not exists updated_at timestamptz not null default now();

create or replace function public.qayda_is_active_super_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admins a
    where a.user_id = auth.uid()
      and a.role = 'super_admin'
      and coalesce(a.is_active, true) = true
  );
$$;

create or replace function public.qayda_admin_list()
returns table(user_id uuid, email text, role text, is_active boolean, created_at timestamptz)
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.qayda_is_active_super_admin() then
    raise exception 'Недостаточно прав';
  end if;
  return query
    select a.user_id, u.email::text, a.role::text,
           coalesce(a.is_active, true), u.created_at
    from public.admins a
    join auth.users u on u.id = a.user_id
    order by case when a.role = 'super_admin' then 0 else 1 end, u.email;
end;
$$;

create or replace function public.qayda_admin_set_role(p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.qayda_is_active_super_admin() then
    raise exception 'Недостаточно прав';
  end if;
  if p_role not in ('admin', 'none') then
    raise exception 'Допустимые значения: admin или none';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'Нельзя менять собственные полномочия';
  end if;
  if exists (select 1 from public.admins where user_id = p_user_id and role = 'super_admin') then
    raise exception 'Нельзя изменять полномочия главного администратора';
  end if;

  if p_role = 'admin' then
    insert into public.admins(user_id, role, is_active, updated_at)
    values (p_user_id, 'admin', true, now())
    on conflict (user_id) do update
      set role = 'admin', is_active = true, updated_at = now();
  else
    delete from public.admins where user_id = p_user_id and role = 'admin';
  end if;
end;
$$;

create or replace function public.qayda_admin_set_active(p_user_id uuid, p_active boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.qayda_is_active_super_admin() then
    raise exception 'Недостаточно прав';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'Нельзя блокировать собственную учётную запись';
  end if;
  if exists (select 1 from public.admins where user_id = p_user_id and role = 'super_admin') then
    raise exception 'Нельзя блокировать главного администратора';
  end if;
  update public.admins
    set is_active = p_active, updated_at = now()
    where user_id = p_user_id and role = 'admin';
  if not found then
    raise exception 'Обычный администратор не найден';
  end if;
end;
$$;

revoke all on function public.qayda_admin_list() from public;
revoke all on function public.qayda_admin_set_role(uuid,text) from public;
revoke all on function public.qayda_admin_set_active(uuid,boolean) from public;
grant execute on function public.qayda_admin_list() to authenticated;
grant execute on function public.qayda_admin_set_role(uuid,text) to authenticated;
grant execute on function public.qayda_admin_set_active(uuid,boolean) to authenticated;

create or replace function public.qayda_admin_find_user(p_email text)
returns table(user_id uuid, email text)
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.qayda_is_active_super_admin() then
    raise exception 'Недостаточно прав';
  end if;
  return query
    select u.id, u.email::text
    from auth.users u
    where lower(u.email) = lower(trim(p_email))
    limit 1;
end;
$$;
revoke all on function public.qayda_admin_find_user(text) from public;
grant execute on function public.qayda_admin_find_user(text) to authenticated;

-- Существующие RLS-политики проекта используют эту проверку.
-- После обновления заблокированный администратор теряет доступ и на уровне БД.
create or replace function public.is_qayda_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admins a
    where a.user_id = auth.uid()
      and a.role in ('admin', 'super_admin')
      and coalesce(a.is_active, true) = true
  );
$$;
