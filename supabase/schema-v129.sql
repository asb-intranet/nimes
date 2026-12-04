begin;
alter table public.employee_planning add column if not exists materials_to_prepare text not null default '', add column if not exists day_fraction numeric, add column if not exists employee_name_snapshot text, add column if not exists employee_daily_cost_snapshot numeric, add column if not exists task_group uuid, add column if not exists start_time time, add column if not exists end_time time;
alter table public.asb_tasks add column if not exists materials_to_prepare text not null default '';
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
  else update public.employee_planning set employee_id=q.employee_id,project_id=q.project_id,title=q.title,start_date=q.start_date,end_date=q.end_date,start_time=q.start_time,end_time=q.end_time,day_fraction=q.day_fraction,color=q.color,notes=q.notes,task_group=q.task_group,materials_to_prepare=q.materials_to_prepare,employee_name_snapshot=q.employee_name_snapshot,employee_daily_cost_snapshot=q.employee_daily_cost_snapshot where id=p.id; end if;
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
create or replace function public.asb_my_data() returns jsonb language sql stable security definer set search_path='' as $$
select jsonb_build_object('planning',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'project_id',p.project_id,'name',j.name,'address',j.address,'color',j.color,'title',p.title,'start_date',p.start_date,'end_date',p.end_date,'notes',p.notes,'start_time',p.start_time,'end_time',p.end_time,'day_fraction',p.day_fraction,'materials_to_prepare',p.materials_to_prepare,'task_group',p.task_group)) from public.employee_planning p join public.projects j on j.id=p.project_id where p.employee_id=public.asb_employee()),'[]'::jsonb),'tasks',coalesce((select jsonb_agg(t) from public.asb_tasks t where (t.employee_id is null or t.employee_id=public.asb_employee()) and exists(select 1 from public.employee_planning p where p.task_group=t.task_group and p.employee_id=public.asb_employee())),'[]'::jsonb),'materials',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'project_id',m.project_id,'content',m.content)) from public.project_materials m where exists(select 1 from public.employee_planning p where p.project_id=m.project_id and p.employee_id=public.asb_employee())),'[]'::jsonb)) $$;
-- Serialize writes and reject overlapping time slots, including drag/resize.
create or replace function public.asb_planning_guard_v129() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if new.start_date is null or coalesce(new.end_date,new.start_date)<new.start_date then raise exception 'Dates invalides'; end if;
 if new.day_fraction is not null and (new.day_fraction<=0 or new.day_fraction>1 or (new.start_time is null)<>(new.end_time is null) or (new.start_time is not null and new.end_time<=new.start_time)) then raise exception 'Créneau invalide'; end if;
 if tg_op='UPDATE' then
  if (new.employee_id,new.start_date,new.end_date,new.start_time,new.end_time) is not distinct from (old.employee_id,old.start_date,old.end_date,old.start_time,old.end_time) then return new; end if;
  -- Allow shrinking an existing historical interval, even if it already overlaps.
  if new.employee_id=old.employee_id and new.start_date>=old.start_date and coalesce(new.end_date,new.start_date)<=coalesce(old.end_date,old.start_date) and new.start_time is not distinct from old.start_time and new.end_time is not distinct from old.end_time then return new; end if;
 end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.employee_id::text,129));
 if exists(select 1 from public.employee_planning p where p.employee_id=new.employee_id and p.id<>new.id and p.start_date<=coalesce(new.end_date,new.start_date) and new.start_date<=coalesce(p.end_date,p.start_date) and coalesce(p.start_time,time '00:00')<coalesce(new.end_time,time '24:00') and coalesce(new.start_time,time '00:00')<coalesce(p.end_time,time '24:00')) then raise exception 'Créneau déjà occupé pour ce salarié'; end if;
 return new;
end $$;
drop trigger if exists asb_planning_guard_v129 on public.employee_planning;
create trigger asb_planning_guard_v129 before insert or update on public.employee_planning for each row execute function public.asb_planning_guard_v129();
create or replace function public.asb_save_planning_v129(rows jsonb,tasks jsonb,edit_id uuid default null,selected_day date default null) returns void language plpgsql security invoker set search_path='' as $$
declare r jsonb; t jsonb; p public.employee_planning%rowtype; q public.employee_planning%rowtype; g uuid:=gen_random_uuid();
begin
 if public.asb_role()<>'admin' then raise exception 'Accès interdit'; end if;
 if jsonb_array_length(rows) not between 1 and 1000 or (edit_id is not null and jsonb_array_length(rows)<>1) then raise exception 'Nombre de créneaux invalide'; end if;
 if edit_id is not null then select * into strict p from public.employee_planning where id=edit_id for update; end if;
 for r in select value from jsonb_array_elements(rows) loop
  q:=jsonb_populate_record(null::public.employee_planning,r);
  if not exists(select 1 from public.employees e where e.id=q.employee_id and coalesce(e.active,true) and not coalesce(e.archived,false)) then raise exception 'Salarié inactif'; end if;
  if not exists(select 1 from public.projects j where j.id=q.project_id and (j.status in ('preparation','en_cours') or j.id=p.project_id)) then raise exception 'Chantier inactif'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(q.employee_id::text,129));
  if not exists(select 1 from public.employee_projects l where l.employee_id=q.employee_id and l.project_id=q.project_id) then insert into public.employee_projects(employee_id,project_id) values(q.employee_id,q.project_id); end if;
  if selected_day is not null then perform public.asb_edit_planning_day(edit_id,selected_day,r,tasks); return; end if;
  if edit_id is not null then
   update public.employee_planning set task_group=g,employee_id=q.employee_id,project_id=q.project_id,title=q.title,start_date=q.start_date,end_date=q.end_date,start_time=q.start_time,end_time=q.end_time,day_fraction=q.day_fraction,color=q.color,notes=q.notes,materials_to_prepare=q.materials_to_prepare,employee_name_snapshot=q.employee_name_snapshot,employee_daily_cost_snapshot=q.employee_daily_cost_snapshot where id=edit_id;
  else
   insert into public.employee_planning(task_group,employee_id,project_id,title,start_date,end_date,start_time,end_time,day_fraction,color,notes,materials_to_prepare,employee_name_snapshot,employee_daily_cost_snapshot) values(g,q.employee_id,q.project_id,q.title,q.start_date,q.end_date,q.start_time,q.end_time,q.day_fraction,q.color,q.notes,q.materials_to_prepare,q.employee_name_snapshot,q.employee_daily_cost_snapshot);
  end if;
 end loop;
 for t in select value from jsonb_array_elements(tasks) loop
  if coalesce(trim(t->>'label'),'')='' then raise exception 'Prestation vide'; end if;
  if nullif(t->>'employee_id','') is not null and not exists(select 1 from public.employee_planning x where x.task_group=g and x.employee_id=(t->>'employee_id')::uuid) then raise exception 'Prestation hors intervention'; end if;
  insert into public.asb_tasks(id,task_group,employee_id,label,materials_to_prepare,done_at,done_by) values(gen_random_uuid(),g,nullif(t->>'employee_id','')::uuid,t->>'label',coalesce(t->>'materials_to_prepare',''),nullif(t->>'done_at','')::timestamptz,nullif(t->>'done_by','')::uuid);
 end loop;
end $$;
revoke all on function public.asb_save_planning_v129(jsonb,jsonb,uuid,date) from public,anon;
grant execute on function public.asb_save_planning_v129(jsonb,jsonb,uuid,date) to authenticated;
notify pgrst,'reload schema';
commit;
