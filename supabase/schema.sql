-- Beer Pong · esquema
create table if not exists jugadores (id text primary key, nombre text not null, alias text[] not null default '{}', creado timestamptz default now());
create table if not exists parejas (id bigserial primary key, j text[] not null, nombre text, creado timestamptz default now());
create table if not exists fechas (fecha date primary key, sede text, creado timestamptz default now());
create table if not exists partidos (id bigserial primary key, fecha date not null references fechas(fecha) on delete cascade, n int not null, g text[] not null, p text[] not null, v int not null check (v between 1 and 6), nota text, creado timestamptz default now());
create table if not exists objetivos (id bigserial primary key, autor text, jugador text, pareja text[], puesto date not null default current_date, texto text not null, regla jsonb, estado text, fecha_logro date, creado timestamptz default now());
create table if not exists config (clave text primary key, valor jsonb);
create table if not exists posts (id bigserial primary key, autor text not null check (char_length(autor) between 1 and 40), texto text check (char_length(texto) <= 1000), foto text, creado timestamptz default now());
create table if not exists likes (post_id bigint references posts(id) on delete cascade, quien text not null check (char_length(quien) between 1 and 40), creado timestamptz default now(), primary key (post_id, quien));
create table if not exists comentarios (id bigserial primary key, post_id bigint references posts(id) on delete cascade, autor text not null check (char_length(autor) between 1 and 40), texto text not null check (char_length(texto) between 1 and 500), creado timestamptz default now());

-- Seguridad: todos leen; solo el admin (usuario logueado) escribe resultados
do $$ declare t text; begin
  foreach t in array array['jugadores','parejas','fechas','partidos','objetivos','config','posts','likes','comentarios'] loop
    execute format('alter table %I enable row level security', t);
    execute format('drop policy if exists leer on %I', t);
    execute format('create policy leer on %I for select using (true)', t);
    execute format('drop policy if exists admin on %I', t);
    execute format('create policy admin on %I for all to authenticated using (true) with check (true)', t);
  end loop;
end $$;
-- Publicaciones: cualquiera publica, da like y comenta (borrar solo el admin)
drop policy if exists publicar on posts; create policy publicar on posts for insert to anon with check (true);
drop policy if exists likear on likes; create policy likear on likes for insert to anon with check (true);
drop policy if exists deslikear on likes; create policy deslikear on likes for delete to anon using (true);
drop policy if exists comentar on comentarios; create policy comentar on comentarios for insert to anon with check (true);

-- Tiempo real
do $$ declare t text; begin
  foreach t in array array['jugadores','parejas','fechas','partidos','objetivos','config','posts','likes','comentarios'] loop
    begin execute format('alter publication supabase_realtime add table %I', t); exception when duplicate_object then null; end;
  end loop;
end $$;

-- Fotos (máx 8 MB, solo imágenes)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos','fotos',true,8388608,array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do nothing;
drop policy if exists "subir fotos" on storage.objects;
create policy "subir fotos" on storage.objects for insert to anon, authenticated with check (bucket_id = 'fotos');
drop policy if exists "ver fotos" on storage.objects;
create policy "ver fotos" on storage.objects for select using (bucket_id = 'fotos');

-- Datos actuales
insert into jugadores (id,nombre,alias) values ('tomas','Huevo',array['Tomás']::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('vito','Tano',array['Vito']::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('ini','Ini',array['Pasos']::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('doman','Doman',array['Domínguez','Dominici']::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('frigo','Frigo','{}'::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('baque','Baqué','{}'::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('lucho','Lucho','{}'::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('jero','Jero','{}'::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('vico','Vico','{}'::text[]) on conflict (id) do nothing;
insert into jugadores (id,nombre,alias) values ('alva','Alva','{}'::text[]) on conflict (id) do nothing;
insert into parejas (j,nombre) select array['tomas','vito']::text[],'Los Altos' where not exists (select 1 from parejas where j=array['tomas','vito']::text[]);
insert into parejas (j,nombre) select array['doman','ini']::text[],'Tetones' where not exists (select 1 from parejas where j=array['doman','ini']::text[]);
insert into fechas (fecha,sede) values ('2026-12-05','Estadio de Ini') on conflict (fecha) do nothing;
insert into partidos (fecha,n,g,p,v,nota) select x.fecha::date,x.n,x.g,x.p,x.v,x.nota from (values
 ('2026-12-05',1,array['doman','ini']::text[],array['vito','tomas']::text[],2,null),
 ('2026-12-05',2,array['doman','ini']::text[],array['frigo','baque']::text[],2,null),
 ('2026-12-05',3,array['lucho','jero']::text[],array['doman','ini']::text[],1,null),
 ('2026-12-05',4,array['vico','alva']::text[],array['lucho','jero']::text[],3,null),
 ('2026-12-05',5,array['vico','alva']::text[],array['vito','tomas']::text[],2,null),
 ('2026-12-05',6,array['frigo','baque']::text[],array['vico','alva']::text[],6,null),
 ('2026-12-05',7,array['doman','ini']::text[],array['frigo','baque']::text[],1,null),
 ('2026-12-05',8,array['doman','ini']::text[],array['lucho','jero']::text[],1,'4 réplicas'),
 ('2026-12-05',9,array['doman','ini']::text[],array['vico','alva']::text[],2,null),
 ('2026-12-05',10,array['vito','tomas']::text[],array['doman','ini']::text[],1,null),
 ('2026-12-05',11,array['frigo','baque']::text[],array['vito','tomas']::text[],3,null),
 ('2026-12-05',12,array['frigo','baque']::text[],array['lucho','jero']::text[],2,null),
 ('2026-12-05',13,array['frigo','baque']::text[],array['vico','alva']::text[],1,null),
 ('2026-12-05',14,array['frigo','baque']::text[],array['doman','ini']::text[],2,null),
 ('2026-12-05',15,array['frigo','baque']::text[],array['lucho','jero']::text[],1,null),
 ('2026-12-05',16,array['vito','tomas']::text[],array['frigo','baque']::text[],2,null),
 ('2026-12-05',17,array['doman','ini']::text[],array['vito','tomas']::text[],1,null),
 ('2026-12-05',18,array['doman','ini']::text[],array['vico','alva']::text[],3,null),
 ('2026-12-05',19,array['lucho','jero']::text[],array['doman','ini']::text[],1,null),
 ('2026-12-05',20,array['lucho','jero']::text[],array['frigo','baque']::text[],1,'5 réplicas'),
 ('2026-12-05',21,array['vito','tomas']::text[],array['lucho','jero']::text[],2,null),
 ('2026-12-05',22,array['vico','alva']::text[],array['vito','tomas']::text[],3,null),
 ('2026-12-05',23,array['vico','alva']::text[],array['doman','ini']::text[],2,null),
 ('2026-12-05',24,array['frigo','baque']::text[],array['vico','alva']::text[],2,null)
) x(fecha,n,g,p,v,nota) where not exists (select 1 from partidos where fecha='2026-12-05');
insert into objetivos (autor,jugador,pareja,puesto,texto,regla,estado) select 'vito',null,array['vito','tomas']::text[],'2026-12-04'::date,'Que Los Altos terminen en el top 3 de efectividad cuando termine la temporada','{"tipo": "top", "n": 3, "por": "efectividad"}'::jsonb,null where not exists (select 1 from objetivos where texto='Que Los Altos terminen en el top 3 de efectividad cuando termine la temporada');
insert into config (clave,valor) values ('finalizado','null'::jsonb) on conflict do nothing;
