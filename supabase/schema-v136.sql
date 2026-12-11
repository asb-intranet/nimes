begin;
create table if not exists public.asb_planning_notes_v136 (
 scope text not null check (scope in ('project','intervention')),
 target_id uuid not null,
 content text not null default '' check (char_length(content)<=8000),
 primary key(scope,target_id)
);
alter table public.asb_planning_notes_v136 enable row level security;
revoke all on public.asb_planning_notes_v136 from public,anon,authenticated;
create or replace function public.asb_notes_v136(week_start date, week_end date) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('scope',n.scope,'target_id',n.target_id,'content',n.content)),'[]'::jsonb) from public.asb_planning_notes_v136 n where public.asb_role()='admin' or (public.asb_employee() is not null and exists(select 1 from public.employee_planning p where p.employee_id=public.asb_employee() and p.start_date<=week_end and coalesce(p.end_date,p.start_date)>=week_start and ((n.scope='project' and n.target_id=p.project_id) or (n.scope='intervention' and n.target_id=coalesce(p.task_group,p.id)))));
$$;
create or replace function public.asb_save_note_v136(note_scope text,note_target uuid,note_content text) returns void language plpgsql security definer set search_path='' as $$
begin
 if public.asb_role() is distinct from 'admin' then raise exception 'Accès interdit'; end if;
 if not ((note_scope='project' and exists(select 1 from public.projects where id=note_target)) or (note_scope='intervention' and exists(select 1 from public.employee_planning where coalesce(task_group,id)=note_target))) then raise exception 'Cible introuvable'; end if;
 if coalesce(trim(note_content),'')='' then delete from public.asb_planning_notes_v136 where scope=note_scope and target_id=note_target;
 else insert into public.asb_planning_notes_v136(scope,target_id,content) values(note_scope,note_target,note_content) on conflict(scope,target_id) do update set content=excluded.content; end if;
end $$;
revoke all on function public.asb_notes_v136(date,date),public.asb_save_note_v136(text,uuid,text) from public,anon;
grant execute on function public.asb_notes_v136(date,date),public.asb_save_note_v136(text,uuid,text) to authenticated;
notify pgrst,'reload schema';
commit;
