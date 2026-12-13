create table if not exists eventos (id bigserial primary key, fecha date references fechas(fecha) on delete cascade, partido_id bigint references partidos(id) on delete cascade, tipo text not null, equipo text[], creado timestamptz default now());
alter table eventos enable row level security;
drop policy if exists leer on eventos; create policy leer on eventos for select using (true);
drop policy if exists admin on eventos; create policy admin on eventos for all to authenticated using (true) with check (true);
do $$ begin alter publication supabase_realtime add table eventos; exception when duplicate_object then null; end $$;
alter table fechas add column if not exists figura text;
