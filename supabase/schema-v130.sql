begin;
alter table public.employees add column if not exists qualifications text[] not null default '{}';
alter table public.asb_tasks add column if not exists sort_order integer not null default 0;
create or replace function public.asb_manage_tasks_v130(plan_id uuid,task_id uuid,operation text,task_label text,material text,recipients uuid[],ordering integer) returns void language plpgsql security invoker set search_path='' as $$
declare g uuid; t public.asb_tasks%rowtype; members uuid[]; target uuid; collective boolean; n integer; previous uuid; same_target boolean;
begin
 if public.asb_role() is distinct from 'admin' then raise exception 'Accès interdit'; end if;
 select task_group into g from public.employee_planning where id=plan_id for update;
 if not found then raise exception 'Intervention introuvable'; end if;
 if g is null then g:=gen_random_uuid(); update public.employee_planning set task_group=g where id=plan_id; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(g::text,130));
 select array_agg(distinct employee_id) into members from public.employee_planning where task_group=g;
 if task_id is not null then select * into strict t from public.asb_tasks where id=task_id and task_group=g for update; end if;
 if operation='delete' then if task_id is null then raise exception 'Prestation manquante'; end if; delete from public.asb_tasks where id=task_id; return; end if;
 if operation='up' then
  if task_id is null then raise exception 'Prestation manquante'; end if;
  with ranked as (select id,row_number() over(order by sort_order,id)::integer as pos from public.asb_tasks where task_group=g) update public.asb_tasks a set sort_order=r.pos from ranked r where a.id=r.id;
  select sort_order into n from public.asb_tasks where id=task_id;
  select id into previous from public.asb_tasks where task_group=g and sort_order=n-1;
  if previous is not null then update public.asb_tasks set sort_order=case when id=task_id then n-1 else n end where id in (task_id,previous); end if; return;
 end if;
 if operation is distinct from 'save' or coalesce(trim(task_label),'')='' or coalesce(cardinality(recipients),0)=0 or not recipients <@ members then raise exception 'Prestation ou destinataires invalides'; end if;
 collective:=cardinality(members)>1 and members <@ recipients;
 same_target:=task_id is not null and ((collective and t.employee_id is null) or (not collective and cardinality(recipients)=1 and t.employee_id=recipients[1]));
 if same_target then update public.asb_tasks set label=trim(task_label),materials_to_prepare=coalesce(material,''),done_at=case when label=trim(task_label) then done_at else null end,done_by=case when label=trim(task_label) then done_by else null end where id=task_id; return; end if;
 select coalesce(max(sort_order),0)+1 into n from public.asb_tasks where task_group=g;
 if task_id is not null then delete from public.asb_tasks where id=task_id; end if;
 if collective then insert into public.asb_tasks(task_group,employee_id,label,materials_to_prepare,sort_order) values(g,null,trim(task_label),coalesce(material,''),n);
 else for target in select distinct unnest(recipients) loop insert into public.asb_tasks(task_group,employee_id,label,materials_to_prepare,sort_order) values(g,target,trim(task_label),coalesce(material,''),n); end loop; end if;
end $$;
revoke all on function public.asb_manage_tasks_v130(uuid,uuid,text,text,text,uuid[],integer) from public,anon;
grant execute on function public.asb_manage_tasks_v130(uuid,uuid,text,text,text,uuid[],integer) to authenticated;
create or replace function public.asb_task_change_v130() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='DELETE' then insert into public.asb_push_events(kind,employee_id,task_group) values('task',old.employee_id,old.task_group); return old; end if;
 if (new.label,new.materials_to_prepare,new.employee_id) is distinct from (old.label,old.materials_to_prepare,old.employee_id) then insert into public.asb_push_events(kind,employee_id,task_group) values('task',new.employee_id,new.task_group); end if;
 return new;
end $$;
revoke all on function public.asb_task_change_v130() from public,anon,authenticated;
drop trigger if exists asb_task_change_v130 on public.asb_tasks;
create trigger asb_task_change_v130 after update or delete on public.asb_tasks for each row execute function public.asb_task_change_v130();
notify pgrst,'reload schema';
commit;
