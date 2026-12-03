begin;
create or replace function public.asb_edit_planning_day(plan_id uuid, selected_day date, replacement jsonb, tasks jsonb default null) returns void language plpgsql security invoker set search_path='' as $$
declare p public.employee_planning%rowtype; q public.employee_planning%rowtype; tail public.employee_planning%rowtype; g uuid; t jsonb; target_emp uuid;
begin
 if public.asb_role()<>'admin' then raise exception 'Accès interdit'; end if;
 select * into strict p from public.employee_planning where id=plan_id for update;
 if selected_day is null or selected_day<p.start_date or selected_day>coalesce(p.end_date,p.start_date) then raise exception 'Journée hors intervention'; end if;
 if replacement is not null then
  q:=jsonb_populate_record(p,replacement); target_emp:=q.employee_id;
  if q.start_date is null or q.end_date is distinct from q.start_date or target_emp is null then raise exception 'Une seule journée requise'; end if;
  if not exists(select 1 from public.employees e where e.id=target_emp and coalesce(e.active,true) and not coalesce(e.archived,false)) then raise exception 'Salarié inactif'; end if;
  if tasks is not null or q.employee_id is distinct from p.employee_id or q.project_id is distinct from p.project_id then
   g:=gen_random_uuid(); q.task_group:=g;
   if tasks is null then select coalesce(jsonb_agg(to_jsonb(a)),'[]'::jsonb) into tasks from public.asb_tasks a where a.task_group=p.task_group and (a.employee_id is null or a.employee_id=p.employee_id); end if;
   for t in select value from jsonb_array_elements(tasks) loop
    insert into public.asb_tasks(id,task_group,employee_id,label,materials_to_prepare,done_at,done_by) values(gen_random_uuid(),g,case when nullif(t->>'employee_id','') is null then null else target_emp end,t->>'label',coalesce(t->>'materials_to_prepare',''),nullif(t->>'done_at','')::timestamptz,nullif(t->>'done_by','')::uuid);
   end loop;
  end if;
 end if;
 if p.start_date=selected_day and coalesce(p.end_date,p.start_date)=selected_day then
  if replacement is null then delete from public.employee_planning where id=p.id;
  else update public.employee_planning set employee_id=q.employee_id,project_id=q.project_id,title=q.title,start_date=q.start_date,end_date=q.end_date,start_time=q.start_time,end_time=q.end_time,color=q.color,notes=q.notes,task_group=q.task_group,materials_to_prepare=q.materials_to_prepare,employee_name_snapshot=q.employee_name_snapshot,employee_daily_cost_snapshot=q.employee_daily_cost_snapshot where id=p.id; end if;
 else
  if selected_day=p.start_date then update public.employee_planning set start_date=selected_day+1 where id=p.id;
  else update public.employee_planning set end_date=selected_day-1 where id=p.id;
   if selected_day<coalesce(p.end_date,p.start_date) then tail:=p; tail.id:=gen_random_uuid(); tail.start_date:=selected_day+1; insert into public.employee_planning select (tail).*; end if;
  end if;
  if replacement is not null then q.id:=gen_random_uuid(); insert into public.employee_planning select (q).*; end if;
 end if;
end $$;
revoke all on function public.asb_edit_planning_day(uuid,date,jsonb,jsonb) from public,anon;
grant execute on function public.asb_edit_planning_day(uuid,date,jsonb,jsonb) to authenticated;
create or replace function public.asb_check_task(task_id uuid, checked boolean) returns void language plpgsql security definer set search_path='' as $$ declare emp uuid:=public.asb_employee(); begin update public.asb_tasks t set done_at=case when checked then now() else null end,done_by=case when checked then emp else null end where t.id=task_id and checked is not null and emp is not null and (t.employee_id is null or t.employee_id=emp) and exists(select 1 from public.employee_planning p where p.task_group=t.task_group and p.employee_id=emp); if not found then raise exception 'Prestation non autorisée'; end if; end $$;
revoke all on function public.asb_check_task(uuid,boolean) from public, anon;
grant execute on function public.asb_check_task(uuid,boolean) to authenticated;
commit;
