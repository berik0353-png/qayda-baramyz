-- Журнал изменений праздничного оформления сайта «Қайда барамыз?»
-- Таблица site_branding и её поля подтверждены кодом административного кабинета.
-- Выполнить один раз в Supabase SQL Editor.

create or replace function public.qayda_log_site_branding_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_id text;
  v_action text;
  v_details jsonb;
begin
  if tg_op = 'INSERT' then
    v_row := to_jsonb(new);
    v_id := coalesce(v_row->>'id', 'site');
    v_action := 'Созданы настройки праздничного оформления';
    v_details := jsonb_build_object('new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'site_branding', v_id, v_details);
    return new;
  elsif tg_op = 'UPDATE' then
    if to_jsonb(old) = to_jsonb(new) then
      return new;
    end if;
    v_row := to_jsonb(new);
    v_id := coalesce(v_row->>'id', 'site');
    v_action := 'Изменено праздничное оформление сайта';
    v_details := jsonb_build_object('old', to_jsonb(old), 'new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'site_branding', v_id, v_details);
    return new;
  elsif tg_op = 'DELETE' then
    v_row := to_jsonb(old);
    v_id := coalesce(v_row->>'id', 'site');
    v_action := 'Удалены настройки праздничного оформления';
    v_details := jsonb_build_object('old', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'site_branding', v_id, v_details);
    return old;
  end if;
  return null;
end;
$$;

drop trigger if exists qayda_log_site_branding_changes on public.site_branding;
create trigger qayda_log_site_branding_changes
after insert or update or delete on public.site_branding
for each row execute function public.qayda_log_site_branding_change();
