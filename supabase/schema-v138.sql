begin;
create table if not exists public.asb_payroll_monthly(employee_id uuid not null references public.employees(id), month date not null check(extract(day from month)=1), employer_cost numeric(12,2) not null check(employer_cost>=0), primary key(employee_id,month));
alter table public.asb_payroll_monthly enable row level security;
revoke all on public.asb_payroll_monthly from public,anon,authenticated;
grant select,insert,update,delete on public.asb_payroll_monthly to authenticated;
drop policy if exists payroll_admin on public.asb_payroll_monthly;
create policy payroll_admin on public.asb_payroll_monthly for all to authenticated using(public.asb_role()='admin') with check(public.asb_role()='admin');
commit;
begin;
alter table public.asb_access add column if not exists storekeeper boolean not null default false;
create or replace function public.asb_is_storekeeper() returns boolean language sql stable security definer set search_path='' as $$ select public.asb_employee() is not null and exists(select 1 from public.asb_access where user_id=auth.uid() and enabled and storekeeper) $$;
revoke all on function public.asb_is_storekeeper() from public;
grant execute on function public.asb_is_storekeeper() to authenticated;
-- Accès limité aux demandes, sans accès aux données financières ou aux fiches salariés.
drop policy if exists asb_v138_store_read on public.asb_material_requests;
create policy asb_v138_store_read on public.asb_material_requests for select to authenticated using(public.asb_is_storekeeper());
drop policy if exists asb_v138_store_update on public.asb_material_requests;
create or replace function public.asb_store_status(request_id uuid,new_status text) returns void language plpgsql security definer set search_path='' as $$ begin if not public.asb_is_storekeeper() then raise exception 'Accès interdit'; end if; if new_status not in ('En attente','En préparation','Prête','Remise') then raise exception 'Statut invalide'; end if; update public.asb_material_requests set status=new_status where id=request_id; end $$;
revoke all on function public.asb_store_status(uuid,text) from public;
grant execute on function public.asb_store_status(uuid,text) to authenticated;
-- RPC dédié pour ne pas exposer les autres colonnes de projets.
create or replace function public.asb_store_projects() returns jsonb language sql stable security definer set search_path='' as $$ select case when public.asb_is_storekeeper() then coalesce((select jsonb_agg(jsonb_build_object('id',id,'name',name)) from public.projects),'[]'::jsonb) else '[]'::jsonb end $$;
revoke all on function public.asb_store_projects() from public;
grant execute on function public.asb_store_projects() to authenticated;
-- Si un garde restrictif existe, autoriser uniquement ce module.
drop policy if exists asb_v113_guard on public.asb_material_requests;
create policy asb_v113_guard on public.asb_material_requests as restrictive for all to anon,authenticated using(public.asb_role()='admin' or public.asb_is_storekeeper()) with check(public.asb_role()='admin' or public.asb_is_storekeeper());
commit;
