begin;
alter table public.asb_tasks add column if not exists materials_to_prepare text not null default '';
commit;
