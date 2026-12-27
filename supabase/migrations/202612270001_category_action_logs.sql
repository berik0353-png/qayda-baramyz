-- Журнал изменений категорий каталога «Қайда барамыз?»
-- Выполнять один раз в Supabase SQL Editor после миграции admin_action_logs.

create or replace function public.qayda_log_category_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_action text;
  v_id text;
  v_details jsonb := '{}'::jsonb;
  v_row jsonb;
begin
  if tg_op = 'INSERT' then
    v_row := to_jsonb(new);
    v_action := 'Добавлена категория';
    v_id := coalesce(v_row->>'id', v_row->>'slug');
    v_details := jsonb_build_object('new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (v_actor, v_action, 'category', v_id, v_details);
    return new;
  elsif tg_op = 'UPDATE' then
    v_row := to_jsonb(new);
    v_action := 'Изменена категория';
    v_id := coalesce(v_row->>'id', v_row->>'slug');
    v_details := jsonb_build_object('old', to_jsonb(old), 'new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (v_actor, v_action, 'category', v_id, v_details);
    return new;
  elsif tg_op = 'DELETE' then
    v_row := to_jsonb(old);
    v_action := 'Удалена категория';
    v_id := coalesce(v_row->>'id', v_row->>'slug');
    v_details := jsonb_build_object('old', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (v_actor, v_action, 'category', v_id, v_details);
    return old;
  end if;
  return null;
end;
$$;

drop trigger if exists qayda_log_category_changes on public.categories;
create trigger qayda_log_category_changes
after insert or update or delete on public.categories
for each row execute function public.qayda_log_category_change();
