-- Solo se puede ser anotador de la fecha que se está jugando (de ayer o de hoy, o con partidos en las últimas 3 horas).
create or replace function anotador_tomar(p_fecha date, p_nombre text, p_dev text) returns json
language plpgsql security definer set search_path = public as $$
declare cur anotador; nm text := left(trim(coalesce(p_nombre,'')), 30);
begin
  if nm = '' or p_dev is null or length(p_dev) < 8 then raise exception 'Falta tu nombre'; end if;
  if not exists (select 1 from fechas where fecha = p_fecha and terminada is null
                 and (fecha >= current_date - 1 or exists (select 1 from partidos where partidos.fecha = p_fecha and creado > now() - interval '3 hours')))
    then raise exception 'La fecha no está en juego'; end if;
  select * into cur from anotador where fecha = p_fecha;
  if found and cur.dev <> p_dev and cur.ping > now() - interval '3 minutes' then raise exception 'ocupado:%', cur.nombre; end if;
  insert into anotador(fecha, nombre, dev, ping) values (p_fecha, nm, p_dev, now())
    on conflict (fecha) do update set nombre = excluded.nombre, dev = excluded.dev, ping = now();
  return json_build_object('ok', true, 'nombre', nm);
end $$;
revoke all on function anotador_tomar(date, text, text) from public;
grant execute on function anotador_tomar(date, text, text) to anon, authenticated;

-- Limpieza de la prueba del anotador (19/12 vuelve a quedar exactamente como estaba)
delete from anotador where fecha in ('2026-12-19', '2026-12-12');
delete from vasos_log where fecha = '2026-12-19' and nombre = 'Prueba Claude';
update config set valor = null where clave = 'vivo:2026-12-19';
update fechas set terminada = '2026-12-20T07:23:09.762+00:00' where fecha = '2026-12-19';
select (select count(*) from anotador) as anotadores, (select count(*) from vasos_log) as log, (select valor from config where clave='vivo:2026-12-19') as vivo, (select terminada from fechas where fecha='2026-12-19') as terminada;
