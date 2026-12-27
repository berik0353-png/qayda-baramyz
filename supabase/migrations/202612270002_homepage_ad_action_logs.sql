-- Журнал рекламных размещений главного экрана «Қайда барамыз?»
-- Фиксирует добавление, продление/изменение и удаление строк очереди.
-- Выполнить один раз в Supabase SQL Editor после базовой миграции admin_action_logs.

create or replace function public.qayda_log_homepage_ad_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_action text;
  v_row jsonb;
  v_id text;
  v_details jsonb := '{}'::jsonb;
begin
  if tg_op = 'INSERT' then
    v_row := to_jsonb(new);
    v_id := v_row->>'id';
    v_action := 'Добавлено размещение на главном экране';
    v_details := jsonb_build_object('new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'homepage_ad', v_id, v_details);
    return new;
  elsif tg_op = 'UPDATE' then
    v_row := to_jsonb(new);
    v_id := v_row->>'id';
    if (to_jsonb(old) - 'paid_end_at' - 'display_order' - 'updated_at')
       = (v_row - 'paid_end_at' - 'display_order' - 'updated_at')
       and (to_jsonb(old)->>'paid_end_at') is not distinct from (v_row->>'paid_end_at')
       and (to_jsonb(old)->>'display_order') is not distinct from (v_row->>'display_order') then
      return new;
    end if;
    v_action := case
      when (to_jsonb(old)->>'paid_end_at') is distinct from (v_row->>'paid_end_at')
        then 'Изменён или продлён срок рекламы на главном экране'
      else 'Изменено размещение на главном экране'
    end;
    v_details := jsonb_build_object('old', to_jsonb(old), 'new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'homepage_ad', v_id, v_details);
    return new;
  elsif tg_op = 'DELETE' then
    v_row := to_jsonb(old);
    v_id := v_row->>'id';
    v_action := 'Удалено размещение с главного экрана';
    v_details := jsonb_build_object('old', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'homepage_ad', v_id, v_details);
    return old;
  end if;
  return null;
end;
$$;

drop trigger if exists qayda_log_homepage_ad_changes on public.homepage_ad_placements;
create trigger qayda_log_homepage_ad_changes
after insert or update or delete on public.homepage_ad_placements
for each row execute function public.qayda_log_homepage_ad_change();
