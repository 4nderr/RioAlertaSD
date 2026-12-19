alter table public.reportes drop constraint if exists reportes_dentro_de_ecuador;
alter table public.reportes add constraint reportes_dentro_de_ecuador check (
  (latitud between -5.02 and 1.68 and longitud between -81.1 and -75.18)
  or (latitud between -1.5 and 0.7 and longitud between -92.1 and -89.2)
) not valid;
