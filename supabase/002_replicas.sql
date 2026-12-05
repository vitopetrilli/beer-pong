alter table partidos add column if not exists replicas int not null default 0 check (replicas between 0 and 50);
update partidos set replicas = substring(nota from '^(\d+) r')::int, nota = null where nota ~ '^\d+ r[eé]plicas?$';
