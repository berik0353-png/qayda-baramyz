-- Журнал версий публичной оферты «Қайда барамыз?»
-- Таблица и поля подтверждены административным интерфейсом.
-- Фиксирует создание/редактирование черновика и публикацию/смену действующей версии.
-- Выполнить один раз в Supabase SQL Editor.

create or replace function public.qayda_log_terms_document_change()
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
    v_id := v_row->>'id';
    v_action := 'Создан черновик документа оферты';
    v_details := jsonb_build_object('new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'terms_document', v_id, v_details);
    return new;
  elsif tg_op = 'UPDATE' then
    if to_jsonb(old) = to_jsonb(new) then
      return new;
    end if;
    v_row := to_jsonb(new);
    v_id := v_row->>'id';
    v_action := case
      when (to_jsonb(old)->>'is_current') is distinct from (v_row->>'is_current')
        or (to_jsonb(old)->>'published_at') is distinct from (v_row->>'published_at')
      then 'Изменён статус публикации документа оферты'
      else 'Изменён черновик документа оферты'
    end;
    v_details := jsonb_build_object('old', to_jsonb(old), 'new', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'terms_document', v_id, v_details);
    return new;
  elsif tg_op = 'DELETE' then
    v_row := to_jsonb(old);
    v_id := v_row->>'id';
    v_action := 'Удалён документ оферты';
    v_details := jsonb_build_object('old', v_row);
    insert into public.admin_action_logs(actor_user_id, action, entity_type, entity_id, details)
    values (auth.uid(), v_action, 'terms_document', v_id, v_details);
    return old;
  end if;
  return null;
end;
$$;

drop trigger if exists qayda_log_terms_document_changes on public.terms_documents;
create trigger qayda_log_terms_document_changes
after insert or update or delete on public.terms_documents
for each row execute function public.qayda_log_terms_document_change();
