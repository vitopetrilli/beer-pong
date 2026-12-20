-- Botón "Terminar fecha"
alter table fechas add column if not exists terminada timestamptz;

-- Suscripciones a notificaciones (cualquiera puede suscribirse; solo la función las lee)
create table if not exists push_subs(endpoint text primary key, sub jsonb not null, creado timestamptz default now());
alter table push_subs enable row level security;
drop policy if exists "suscribirse" on push_subs;
create policy "suscribirse" on push_subs for insert to anon, authenticated with check (true);

-- Claves privadas de la app: sin políticas, solo las ve la función del servidor
create table if not exists secretos(clave text primary key, valor jsonb);
alter table secretos enable row level security;

-- Evento: Ini la metió picando en el partido 3 de la fecha 19/12
insert into eventos(fecha,partido_id,tipo,equipo)
select '2026-12-19',37,'picando',array['ini']
where not exists (select 1 from eventos where partido_id=37 and tipo='picando');
