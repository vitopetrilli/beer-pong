-- Anotador de vasos: cualquiera puede anotar poniendo su nombre, uno solo a la vez por fecha.
-- Todo pasa por funciones del servidor que validan: que sea el anotador, que haya partido en juego,
-- que el jugador esté en ese partido y que ningún lado pase de 6.

create table if not exists anotador(
  fecha date primary key,
  nombre text not null,
  dev text not null,
  ping timestamptz not null default now()
);
alter table anotador enable row level security;
drop policy if exists "todos leen anotador" on anotador;
create policy "todos leen anotador" on anotador for select using (true);
drop policy if exists "admin saca anotador" on anotador;
create policy "admin saca anotador" on anotador for delete to authenticated using (true);
do $$ begin alter publication supabase_realtime add table anotador; exception when duplicate_object then null; end $$;

create table if not exists vasos_log(
  id bigserial primary key,
  fecha date not null,
  n int,
  jugador text not null,
  delta int not null,
  nombre text,
  creado timestamptz default now()
);
alter table vasos_log enable row level security;
drop policy if exists "admin lee historial" on vasos_log;
create policy "admin lee historial" on vasos_log for select to authenticated using (true);

create or replace function anotador_tomar(p_fecha date, p_nombre text, p_dev text) returns json
language plpgsql security definer set search_path = public as $$
declare cur anotador; nm text := left(trim(coalesce(p_nombre,'')), 30);
begin
  if nm = '' or p_dev is null or length(p_dev) < 8 then raise exception 'Falta tu nombre'; end if;
  if not exists (select 1 from fechas where fecha = p_fecha and terminada is null) then raise exception 'La fecha no está en juego'; end if;
  select * into cur from anotador where fecha = p_fecha;
  if found and cur.dev <> p_dev and cur.ping > now() - interval '3 minutes' then raise exception 'ocupado:%', cur.nombre; end if;
  insert into anotador(fecha, nombre, dev, ping) values (p_fecha, nm, p_dev, now())
    on conflict (fecha) do update set nombre = excluded.nombre, dev = excluded.dev, ping = now();
  return json_build_object('ok', true, 'nombre', nm);
end $$;

create or replace function anotador_soltar(p_fecha date, p_dev text) returns void
language sql security definer set search_path = public as $$
  delete from anotador where fecha = p_fecha and dev = p_dev;
$$;

create or replace function anotar_vaso(p_fecha date, p_dev text, p_jug text, p_delta int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare cur anotador; v jsonb; side text; ta jsonb; tb jsonb; ca int; cb int; c int;
begin
  select * into cur from anotador where fecha = p_fecha;
  if not found or cur.dev <> p_dev then raise exception 'Ya no sos el anotador'; end if;
  if p_delta not in (1, -1) then raise exception 'Dato inválido'; end if;
  select valor into v from config where clave = 'vivo:' || p_fecha for update;
  if v is null or jsonb_typeof(v) <> 'object' then raise exception 'No hay partido en juego'; end if;
  if (v->'a') ? p_jug then side := 'a'; elsif (v->'b') ? p_jug then side := 'b';
  else raise exception 'Ese jugador no está en el partido'; end if;
  ta := coalesce(v->'ta', '{}'::jsonb); tb := coalesce(v->'tb', '{}'::jsonb);
  ca := coalesce((v->>'ca')::int, 0); cb := coalesce((v->>'cb')::int, 0);
  if p_delta = 1 and (ca >= 6 or cb >= 6) then raise exception 'El partido ya terminó'; end if;
  if side = 'a' then
    c := coalesce((ta->>p_jug)::int, 0) + p_delta; if c < 0 then raise exception 'No hay vaso para sacar'; end if;
    ta := ta || jsonb_build_object(p_jug, c); ca := ca + p_delta;
  else
    c := coalesce((tb->>p_jug)::int, 0) + p_delta; if c < 0 then raise exception 'No hay vaso para sacar'; end if;
    tb := tb || jsonb_build_object(p_jug, c); cb := cb + p_delta;
  end if;
  v := v || jsonb_build_object('ta', ta, 'tb', tb, 'ca', ca, 'cb', cb,
         't', (extract(epoch from now()) * 1000)::bigint, 'anot', cur.nombre);
  update config set valor = v where clave = 'vivo:' || p_fecha;
  update anotador set ping = now() where fecha = p_fecha;
  insert into vasos_log(fecha, n, jugador, delta, nombre) values (p_fecha, (v->>'n')::int, p_jug, p_delta, cur.nombre);
  return v;
end $$;

revoke all on function anotador_tomar(date, text, text) from public;
revoke all on function anotador_soltar(date, text) from public;
revoke all on function anotar_vaso(date, text, text, int) from public;
grant execute on function anotador_tomar(date, text, text) to anon, authenticated;
grant execute on function anotador_soltar(date, text) to anon, authenticated;
grant execute on function anotar_vaso(date, text, text, int) to anon, authenticated;
