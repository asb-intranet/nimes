begin;
-- V138 prerequisite. No change to admin or payroll permissions.
create or replace function public.asb_store_projects() returns jsonb language sql stable security definer set search_path='' as $$ select case when public.asb_is_storekeeper() then coalesce((select jsonb_agg(jsonb_build_object('id',id,'name',name,'status',status)) from public.projects),'[]'::jsonb) else '[]'::jsonb end $$;
do $$ declare t text; begin foreach t in array array['project_materials','project_invoices','merchandise_returns','asb_material_requests'] loop
execute format('alter table public.%I enable row level security',t);
execute format('drop policy if exists asb_v113_guard on public.%I',t);
execute format('create policy asb_v113_guard on public.%I as restrictive for all to anon,authenticated using (public.asb_role()=''admin'' or public.asb_is_storekeeper()) with check (public.asb_role()=''admin'' or public.asb_is_storekeeper())',t);
execute format('drop policy if exists asb_v139_store on public.%I',t);
execute format('create policy asb_v139_store on public.%I for all to authenticated using (public.asb_is_storekeeper()) with check (public.asb_is_storekeeper())',t);
execute format('grant select,insert,update,delete on public.%I to authenticated',t);
end loop; end $$;
-- Upload only in dedicated folder, not other chantier documents.
drop policy if exists asb_v113_storage_guard on storage.objects;
create policy asb_v113_storage_guard on storage.objects as restrictive for all to anon,authenticated using(public.asb_role()='admin' or (public.asb_is_storekeeper() and bucket_id in ('photos','documents') and name like 'magasinier/%')) with check(public.asb_role()='admin' or (public.asb_is_storekeeper() and bucket_id in ('photos','documents') and name like 'magasinier/%'));
drop policy if exists asb_v139_store_upload on storage.objects;
create policy asb_v139_store_upload on storage.objects for insert to authenticated with check(public.asb_is_storekeeper() and bucket_id in ('photos','documents') and name like 'magasinier/%');
commit;
