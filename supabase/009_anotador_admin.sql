-- El admin puede anotar en cualquier momento: el anotador queda en pausa hasta que el admin le devuelva el control.
alter table anotador add column if not exists admin boolean not null default false;
drop policy if exists "admin pausa anotador" on anotador;
create policy "admin pausa anotador" on anotador for update to authenticated using (true) with check (true);

create or replace function anotar_vaso(p_fecha date, p_dev text, p_jug text, p_delta int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare cur anotador; v jsonb; side text; ta jsonb; tb jsonb; ca int; cb int; c int;
begin
  select * into cur from anotador where fecha = p_fecha;
  if not found or cur.dev <> p_dev then raise exception 'Ya no sos el anotador'; end if;
  if cur.admin then raise exception 'Ahora anota el admin'; end if;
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
revoke all on function anotar_vaso(date, text, text, int) from public;
grant execute on function anotar_vaso(date, text, text, int) to anon, authenticated;
