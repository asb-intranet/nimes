begin;
create or replace function public.asb_team_days_v131(anchor_id uuid, edits jsonb) returns void language plpgsql security invoker set search_path='' as $$
declare a public.employee_planning%rowtype; p public.employee_planning%rowtype; e public.employees%rowtype; x jsonb; d date; emp uuid; g uuid; s text; actual text; n integer; st time; en time; f numeric;
begin
 if public.asb_role() is distinct from 'admin' then raise exception 'Accès interdit'; end if;
 if jsonb_typeof(edits) is distinct from 'array' or jsonb_array_length(edits) not between 1 and 500 then raise exception 'Modifications invalides'; end if;
 select * into strict a from public.employee_planning where id=anchor_id;
 g:=coalesce(a.task_group,gen_random_uuid());
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(g::text,130));
 if a.task_group is null then update public.employee_planning set task_group=g where id=anchor_id and task_group is null; if not found then raise exception 'Actualiser le planning'; end if; end if;
 for emp in select distinct (value->>'employee_id')::uuid from jsonb_array_elements(edits) order by 1 loop perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(emp::text,129)); end loop;
 for x in select value from jsonb_array_elements(edits) loop
  emp:=(x->>'employee_id')::uuid; d:=(x->>'day')::date; s:=x->>'slot';
  if d is null or s is null or s not in ('off','full','am','pm') then raise exception 'Créneau invalide'; end if;
  select * into strict e from public.employees where id=emp and coalesce(active,true) and not coalesce(archived,false);
  select count(*) into n from public.employee_planning where task_group=g and employee_id=emp and start_date<=d and coalesce(end_date,start_date)>=d;
  if n>1 then raise exception 'Créneau multiple : utiliser la modification individuelle'; end if;
  actual:='off';
  if n=1 then select * into strict p from public.employee_planning where task_group=g and employee_id=emp and start_date<=d and coalesce(end_date,start_date)>=d for update;
   actual:=case when p.start_time is null and p.end_time is null then 'full' when p.day_fraction=.5 and p.start_time='08:00' and p.end_time='11:30' then 'am' when p.day_fraction=.5 and p.start_time='13:00' and p.end_time='16:30' then 'pm' else 'custom' end;
  end if;
  if actual='custom' or actual is distinct from x->>'expected' then raise exception 'Planning modifié ou créneau spécial : actualiser'; end if;
  if s=actual then continue; end if;
  st:=case s when 'am' then '08:00'::time when 'pm' then '13:00'::time else null end; en:=case s when 'am' then '11:30'::time when 'pm' then '16:30'::time else null end; f:=case when s='full' then 1 else .5 end;
  if n=1 then
   perform public.asb_edit_planning_day(p.id,d,case when s='off' then null else jsonb_build_object('start_date',d,'end_date',d,'start_time',st,'end_time',en,'day_fraction',f) end,null);
  elsif s<>'off' then
   if not exists(select 1 from public.projects where id=a.project_id and status in ('preparation','en_cours')) then raise exception 'Chantier inactif'; end if;
   if not exists(select 1 from public.employee_projects where employee_id=emp and project_id=a.project_id) then insert into public.employee_projects(employee_id,project_id) values(emp,a.project_id); end if;
   insert into public.employee_planning(task_group,employee_id,project_id,title,start_date,end_date,start_time,end_time,day_fraction,color,notes,materials_to_prepare,employee_name_snapshot,employee_daily_cost_snapshot) values(g,emp,a.project_id,a.title,d,d,st,en,f,a.color,a.notes,a.materials_to_prepare,concat_ws(' ',e.firstname,e.lastname),coalesce(e.daily_cost,0));
  end if;
 end loop;
end $$;
revoke all on function public.asb_team_days_v131(uuid,jsonb) from public,anon;
grant execute on function public.asb_team_days_v131(uuid,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
