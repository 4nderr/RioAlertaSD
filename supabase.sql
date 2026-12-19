create table if not exists public.reportes (
  id uuid primary key,
  tipo text not null,
  titulo text not null check (char_length(titulo) <= 140),
  descripcion text not null default '',
  latitud double precision not null,
  longitud double precision not null,
  fecha timestamptz not null default now(),
  nivel_agua text not null default 'Sin agua',
  confirmaciones integer not null default 1,
  atendido boolean not null default false,
  foto_data text,
  es_historico boolean not null default false,
  fuente text,
  clave text
);

alter table public.reportes enable row level security;

grant select, insert on public.reportes to anon, authenticated;

drop policy if exists "leer reportes" on public.reportes;
create policy "leer reportes" on public.reportes
  for select to anon, authenticated using (true);

drop policy if exists "crear reportes" on public.reportes;
create policy "crear reportes" on public.reportes
  for insert to anon, authenticated
  with check (confirmaciones = 1 and atendido = false and es_historico = false);

create or replace function public.confirmar_reporte(reporte_id uuid)
returns void language sql security definer set search_path = public as $$
  update reportes set confirmaciones = confirmaciones + 1 where id = reporte_id and not atendido;
$$;

create or replace function public.marcar_atendido(reporte_id uuid)
returns void language sql security definer set search_path = public as $$
  update reportes set atendido = true where id = reporte_id;
$$;

grant execute on function public.confirmar_reporte(uuid) to anon, authenticated;
grant execute on function public.marcar_atendido(uuid) to anon, authenticated;

insert into public.reportes (id, tipo, titulo, descripcion, latitud, longitud, fecha, nivel_agua, confirmaciones, atendido, es_historico, fuente, clave) values
('11111111-1111-4111-8111-000000000001', 'Socavón', 'Hundimiento en Av. De los Colonos y Esmeraldas',
 'Hundimiento identificado el 18 de octubre cerca del redondel del Sueño de Bolívar. Las lluvias del 16 de noviembre lo agravaron. El 2 de diciembre un bus interprovincial cayó en el socavón: 2 fallecidos y 13 heridos.',
 -0.2466, -79.1795, '2026-10-18 08:00-05', 'Sin agua', 14, false, true, 'El Comercio, 2 de diciembre de 2026', 'bus'),
('11111111-1111-4111-8111-000000000002', 'Socavón', 'Socavón en urbanizaciones Chigüilpe y Centenario',
 'Socavón en la Av. De los Colonos que dejó viviendas inundadas. Los vecinos protestaron por falta de atención municipal.',
 -0.2400, -79.1850, '2026-11-26 08:00-05', 'Rodilla', 6, false, true, 'La Hora, 26 de noviembre de 2026', null),
('11111111-1111-4111-8111-000000000003', 'Río desbordado', 'Río Blanco desbordado en Valle Hermoso',
 'El río Blanco se desbordó la noche del 16 de noviembre tras lluvias intensas.',
 -0.0960, -79.2760, '2026-11-16 08:00-05', 'Cintura', 4, false, true, 'El Universo, 16 de noviembre de 2026', null),
('11111111-1111-4111-8111-000000000004', 'Inundación', 'Viviendas inundadas en barrio Niño de Belén',
 'Acumulación de agua en la Av. Esmeraldas que afectó varias viviendas.',
 -0.2330, -79.1900, '2026-11-16 08:00-05', 'Rodilla', 3, false, true, 'El Universo, 16 de noviembre de 2026', null),
('11111111-1111-4111-8111-000000000005', 'Vía cerrada', 'Deslizamiento en vía Alóag–Santo Domingo, km 83',
 'Vía cerrada por deslizamiento de tierra; el talud sigue inestable.',
 -0.3780, -78.9900, '2026-11-10 08:00-05', 'Sin agua', 9, false, true, 'Primicias, 10 de noviembre de 2026', null)
on conflict (id) do nothing;

insert into public.reportes (id, tipo, titulo, descripcion, latitud, longitud, fecha, nivel_agua, confirmaciones, atendido, es_historico, fuente, clave) values
('11111111-1111-4111-8111-000000000006', 'Deslizamiento', 'Deslizamiento sobre vivienda en Recinto Nuevo Israel',
 'Deslizamiento de tierra sobre una vivienda de cemento y zinc. Fallecieron 5 personas: 4 niños y 1 adolescente. 23 personas afectadas y 1 vivienda destruida. Ubicación aproximada: centro del recinto según OpenStreetMap.',
 -0.2446, -79.3465, '2026-12-05 23:00-05', 'Sin agua', 1, false, true, 'SNGR, SitRep 133 (8 de diciembre de 2026)', null),
('11111111-1111-4111-8111-000000000007', 'Río desbordado', 'Desborde del río Baba en San Gabriel del Baba',
 'Las lluvias de la noche del 4 de diciembre desbordaron el río Baba: 82 personas damnificadas, 55 viviendas afectadas y 5 destruidas. Ubicación aproximada: centro del poblado según OpenStreetMap.',
 -0.3041, -79.1541, '2026-12-04 20:00-05', 'Rodilla', 1, false, true, 'SNGR, SitRep 133 (8 de diciembre de 2026)', null)
on conflict (id) do nothing;

alter table public.reportes drop constraint if exists reportes_dentro_de_ecuador;
alter table public.reportes add constraint reportes_dentro_de_ecuador check (
  (latitud between -5.02 and 1.68 and longitud between -81.1 and -75.18)
  or (latitud between -1.5 and 0.7 and longitud between -92.1 and -89.2)
) not valid;
