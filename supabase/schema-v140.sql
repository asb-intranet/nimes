begin;
create table if not exists public.asb_absences(id uuid primary key default gen_random_uuid(),employee_id uuid not null references public.employees(id),kind text not null check(kind in ('absence','leave')),start_date date not null,end_date date not null check(end_date>=start_date),slot text not null check(slot in ('full','am','pm')),reason text not null,note text not null default '');
alter table public.asb_absences enable row level security;
drop policy if exists asb_absences_admin on public.asb_absences;
create policy asb_absences_admin on public.asb_absences for all to authenticated using(public.asb_role()='admin') with check(public.asb_role()='admin');
revoke all on public.asb_absences from anon,authenticated;
grant select,insert,update,delete on public.asb_absences to authenticated;
create or replace function public.asb_my_absences_v140() returns jsonb language sql stable security definer set search_path='' as $$ select coalesce(jsonb_agg(jsonb_build_object('id',id,'kind',kind,'start_date',start_date,'end_date',end_date,'slot',slot)),'[]'::jsonb) from public.asb_absences where employee_id=public.asb_employee() $$;
revoke all on function public.asb_my_absences_v140() from public,anon;
grant execute on function public.asb_my_absences_v140() to authenticated;
create or replace function public.asb_absence_conflict_v140() returns trigger language plpgsql security definer set search_path='' as $$
begin
perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.employee_id::text,140));
if tg_table_name='asb_absences' then
 if exists(select 1 from public.asb_absences a where a.employee_id=new.employee_id and a.id<>new.id and a.start_date<=new.end_date and a.end_date>=new.start_date and (a.slot='full' or new.slot='full' or a.slot=new.slot)) or exists(select 1 from public.employee_planning p where p.employee_id=new.employee_id and p.start_date<=new.end_date and coalesce(p.end_date,p.start_date)>=new.start_date and (new.slot='full' or p.start_time is null or p.end_time is null or (new.slot='am' and p.start_time::time<'12:00'::time) or (new.slot='pm' and p.end_time::time>'12:00'::time))) then raise exception 'Créneau déjà occupé : modifiez d’abord l’affectation ou l’absence existante.'; end if;
else
 if exists(select 1 from public.asb_absences a where a.employee_id=new.employee_id and a.start_date<=coalesce(new.end_date,new.start_date) and a.end_date>=new.start_date and (a.slot='full' or new.start_time is null or new.end_time is null or (a.slot='am' and new.start_time::time<'12:00'::time) or (a.slot='pm' and new.end_time::time>'12:00'::time))) then raise exception 'Salarié absent ou en congés sur ce créneau.'; end if;
end if; return new; end $$;
revoke all on function public.asb_absence_conflict_v140() from public,anon,authenticated;
drop trigger if exists asb_absence_conflict_v140 on public.asb_absences;
create trigger asb_absence_conflict_v140 before insert or update on public.asb_absences for each row execute function public.asb_absence_conflict_v140();
drop trigger if exists asb_absence_conflict_v140 on public.employee_planning;
create trigger asb_absence_conflict_v140 before insert or update of employee_id,start_date,end_date,start_time,end_time on public.employee_planning for each row execute function public.asb_absence_conflict_v140();
commit;
