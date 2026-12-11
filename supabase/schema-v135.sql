begin;
create or replace function public.asb_intervention_v135(anchor_id uuid, operation text, new_title text) returns void language plpgsql security invoker set search_path='' as $$
declare g uuid;
begin
 if public.asb_role() is distinct from 'admin' then raise exception 'Accès interdit'; end if;
 select task_group into g from public.employee_planning where id=anchor_id for update;
 if not found then raise exception 'Intervention introuvable'; end if;
 if g is not null then perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(g::text,130)); end if;
 if operation='rename' then
  if coalesce(trim(new_title),'')='' then raise exception 'Intitulé obligatoire'; end if;
  update public.employee_planning set title=trim(new_title) where (g is not null and task_group=g) or id=anchor_id;
 elsif operation='delete' then
  if g is not null then delete from public.asb_tasks where task_group=g; end if;
  delete from public.employee_planning where (g is not null and task_group=g) or id=anchor_id;
 else raise exception 'Action inconnue'; end if;
end $$;
revoke all on function public.asb_intervention_v135(uuid,text,text) from public,anon;
grant execute on function public.asb_intervention_v135(uuid,text,text) to authenticated;
notify pgrst,'reload schema';
commit;
