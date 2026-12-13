alter table partidos alter column fecha drop not null;
alter table partidos add column if not exists dia date;
alter table partidos drop constraint if exists partido_con_dia;
alter table partidos add constraint partido_con_dia check (fecha is not null or dia is not null);
