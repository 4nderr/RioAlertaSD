alter table public.reportes add column if not exists estado_municipal text not null default 'pendiente';
alter table public.reportes add column if not exists responsable text;
alter table public.reportes add column if not exists nota_municipal text;
alter table public.reportes add column if not exists actualizado_municipal timestamptz;

alter table public.reportes drop constraint if exists reportes_estado_municipal_check;
alter table public.reportes add constraint reportes_estado_municipal_check
  check (estado_municipal in ('pendiente', 'recibido', 'en_atencion', 'atendido'));

drop policy if exists "crear reportes" on public.reportes;
create policy "crear reportes" on public.reportes
  for insert to anon, authenticated
  with check (confirmaciones = 1 and atendido = false and es_historico = false
              and estado_municipal = 'pendiente' and responsable is null);

create table if not exists public.funcionarios (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nombre text not null,
  institucion text not null default 'GAD Municipal de Santo Domingo'
);
alter table public.funcionarios enable row level security;
grant select on public.funcionarios to authenticated;
drop policy if exists "ver propio perfil" on public.funcionarios;
create policy "ver propio perfil" on public.funcionarios
  for select to authenticated using (user_id = auth.uid());

create table if not exists public.historial_atencion (
  id bigint generated always as identity primary key,
  reporte_id uuid not null references public.reportes(id) on delete cascade,
  estado text not null,
  nota text,
  funcionario text not null,
  institucion text not null,
  fecha timestamptz not null default now()
);
alter table public.historial_atencion enable row level security;
grant select on public.historial_atencion to anon, authenticated;
drop policy if exists "leer historial" on public.historial_atencion;
create policy "leer historial" on public.historial_atencion
  for select to anon, authenticated using (true);

drop function if exists public.marcar_atendido(uuid);

create or replace function public.actualizar_atencion(p_reporte uuid, p_estado text, p_nota text default null)
returns void language plpgsql security definer set search_path = public as $$
declare
  f public.funcionarios;
begin
  select * into f from public.funcionarios where user_id = auth.uid();
  if not found then
    raise exception 'Solo funcionarios autorizados pueden cambiar el estado' using errcode = '42501';
  end if;
  if p_estado not in ('recibido', 'en_atencion', 'atendido') then
    raise exception 'Estado inválido: %', p_estado;
  end if;
  update public.reportes
     set estado_municipal = p_estado,
         atendido = (p_estado = 'atendido'),
         responsable = f.nombre || ' (' || f.institucion || ')',
         nota_municipal = nullif(trim(p_nota), ''),
         actualizado_municipal = now()
   where id = p_reporte;
  if not found then
    raise exception 'El reporte no existe';
  end if;
  insert into public.historial_atencion (reporte_id, estado, nota, funcionario, institucion)
  values (p_reporte, p_estado, nullif(trim(p_nota), ''), f.nombre, f.institucion);
end;
$$;

revoke execute on function public.actualizar_atencion(uuid, text, text) from public, anon;
grant execute on function public.actualizar_atencion(uuid, text, text) to authenticated;
