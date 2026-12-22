# Río Alerta SD

**🥈 Segundo lugar general en el [TsáchiTech Fest 2026](https://gdg.community.dev/events/details/google-gdg-santo-domingo-de-los-tsachilas-presents-tsachitech-fest/)**, hackathon de tecnología e innovación de GDG Santo Domingo de los Tsáchilas (19 de diciembre de 2026).

App para iPhone que alerta sobre inundaciones y socavones en **Santo Domingo de los Tsáchilas, Ecuador**, y hace que los reportes ciudadanos lleguen al municipio y se atiendan.

> *"Waze te dice dónde está el hueco. Río Alerta hace que lo tapen."*

<p align="center">
  <img src="capturas/inicio.jpg" width="23%" alt="Inicio: semáforo de riesgo con el detalle de cada factor">
  <img src="capturas/mapa.jpg" width="23%" alt="Mapa de riesgo con zonas y reportes">
  <img src="capturas/reportar.jpg" width="23%" alt="Formulario para reportar un socavón con foto y ubicación">
  <img src="capturas/municipio.jpg" width="23%" alt="Panel municipal con reportes sin atender y mapa de calor">
</p>

## El problema
El 2 de diciembre de 2026 un bus cayó en un socavón de la Av. De los Colonos y Esmeraldas: 2 personas fallecidas y 13 heridas. El hundimiento se conocía desde el 18 de octubre. Las lluvias de El Niño causaron además deslizamientos e inundaciones en la provincia (SNGR, SitRep 133).

## Qué hace
- **Semáforo de riesgo (0–100):** combina la probabilidad de lluvia fuerte en 24 h, la lluvia acumulada de 72 h, la zona donde estás y los reportes cercanos. Cada punto muestra de dónde sale.
- **Pronóstico con fuente:** ensamble ECMWF de 51 miembros (Open-Meteo), comparación de modelos ECMWF, GFS e ICON y umbrales calculados con 26 años de datos ERA5 de la ciudad.
- **Reportes ciudadanos en línea:** socavones, inundaciones, deslizamientos y vías cerradas, con foto, nivel del agua y ubicación. Los vecinos confirman (+1) y el reporte se escala solo.
- **Panel municipal con inicio de sesión:** solo funcionarios autorizados cambian el estado (Recibido → En atención → Atendido). Cada cambio queda en un historial público.
- **Alertas por ubicación:** notificación al entrar a una zona de riesgo o al pasar a menos de 200 m de un socavón sin atender.
- **Emergencia:** ECU 911, "Estoy a salvo" por WhatsApp o SMS con tu ubicación GPS, contactos de emergencia, albergues oficiales de la SNGR y mochila de emergencia.
- **Widget** para la pantalla de inicio y de bloqueo.
- **Modo demo:** simular tormenta y simular ubicación (menú ⋯ de Inicio).

## Tecnología
- SwiftUI (iOS 17+), MapKit, Swift Charts, WidgetKit, UserNotifications.
- Supabase: base de datos Postgres con Row Level Security, funciones RPC y Supabase Auth.
- Open-Meteo: pronóstico, ensamble y reanálisis ERA5.

## Decisiones técnicas
- **Permisos en el servidor, no en la app:** Row Level Security y funciones RPC validan cada cambio de estado. Tener una cuenta no basta: hay que estar en la tabla de funcionarios.
- **Funciona sin señal:** los reportes se guardan en el teléfono y se suben solos cuando vuelve la conexión.
- **Umbrales locales:** lluvia fuerte (25 mm/día) y extrema (52 mm/día) calculadas con datos de Santo Domingo de 2000 a 2025, no copiadas de otra ciudad.
- **Incertidumbre a la vista:** la app compara tres modelos y avisa cuando no coinciden.

## Datos y fuentes
- **Lluvia:** Open-Meteo (ECMWF IFS, GFS, ICON) y reanálisis ERA5 de Copernicus. Scripts del análisis en `analisis/`.
- **Eventos y albergues:** Secretaría Nacional de Gestión de Riesgos, SitRep 133 (8 de diciembre de 2026).
- **Casos de socavones:** El Comercio, El Universo, La Hora y Primicias (noviembre–diciembre de 2026).

## Limitaciones
- Es un prototipo de hackathon: no es una app oficial ni está afiliada al GAD Municipal, al ECU 911 o a la SNGR.
- Las zonas de riesgo son **referenciales**: la SNGR no publica su mapa de amenazas en un formato descargable.
- La lluvia de 72 h es una estimación de modelo, no una medición de pluviómetro.
- Las alertas por ubicación funcionan con la app abierta.

## Autoría
Desarrollado por **Ander Humberto López Balcázar** ([@4nderr](https://github.com/4nderr)), estudiante de la ESPE: definición de funciones, desarrollo asistido por IA (Claude), base de datos y pruebas en iPhone. El proyecto se presentó en un equipo de 4 personas, que aportó ideas.
