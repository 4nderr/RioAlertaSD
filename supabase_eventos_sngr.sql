insert into public.reportes (id, tipo, titulo, descripcion, latitud, longitud, fecha, nivel_agua, confirmaciones, atendido, es_historico, fuente, clave) values
('11111111-1111-4111-8111-000000000006', 'Deslizamiento', 'Deslizamiento sobre vivienda en Recinto Nuevo Israel',
 'Deslizamiento de tierra sobre una vivienda de cemento y zinc. Fallecieron 5 personas: 4 niños y 1 adolescente. 23 personas afectadas y 1 vivienda destruida. Ubicación aproximada: centro del recinto según OpenStreetMap.',
 -0.2446, -79.3465, '2026-12-05 23:00-05', 'Sin agua', 1, false, true, 'SNGR, SitRep 133 (8 de diciembre de 2026)', null),
('11111111-1111-4111-8111-000000000007', 'Río desbordado', 'Desborde del río Baba en San Gabriel del Baba',
 'Las lluvias de la noche del 4 de diciembre desbordaron el río Baba: 82 personas damnificadas, 55 viviendas afectadas y 5 destruidas. Ubicación aproximada: centro del poblado según OpenStreetMap.',
 -0.3041, -79.1541, '2026-12-04 20:00-05', 'Rodilla', 1, false, true, 'SNGR, SitRep 133 (8 de diciembre de 2026)', null)
on conflict (id) do nothing;
