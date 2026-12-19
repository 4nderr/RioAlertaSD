# Río Alerta SD

App para iPhone que alerta sobre inundaciones y socavones en **Santo Domingo de los Tsáchilas, Ecuador**, y hace que los reportes ciudadanos lleguen al municipio y se atiendan.

> *"Waze te dice dónde está el hueco. Río Alerta hace que lo tapen."*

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

## Cómo ejecutarlo
1. Abre `RioAlertaSD.xcodeproj` en Xcode.
2. En **Signing & Capabilities**, elige tu equipo y, si hace falta, cambia el Bundle Identifier.
3. Ejecuta en el simulador o en tu iPhone con ▶.

### Base de datos propia (opcional)
1. Crea un proyecto en [supabase.com](https://supabase.com).
2. En el SQL Editor, ejecuta en orden: `supabase.sql`, `supabase_eventos_sngr.sql` y `supabase_municipio.sql`.
3. Pon la URL del proyecto y la clave **publishable / anon** en `RioAlertaSD/Config.swift`.
4. Para crear un funcionario: crea el usuario en **Authentication → Users** y agrégalo a la tabla `funcionarios`.

La clave de `Config.swift` es la clave pública de Supabase, hecha para ir dentro de la app. Lo que protege los datos son las políticas de seguridad de la base de datos. Nunca subas la clave `service_role` ni la contraseña de la base de datos.

## Datos y fuentes
- **Lluvia:** Open-Meteo (ECMWF IFS, GFS, ICON) y reanálisis ERA5 de Copernicus. Scripts del análisis en `analisis/`.
- **Eventos y albergues:** Secretaría Nacional de Gestión de Riesgos, SitRep 133 (8 de diciembre de 2026).
- **Casos de socavones:** El Comercio, El Universo, La Hora y Primicias (noviembre–diciembre de 2026).

## Limitaciones
- Las zonas de riesgo son **referenciales**: la SNGR no publica su mapa de amenazas en un formato descargable.
- La lluvia de 72 h es una estimación de modelo, no una medición de pluviómetro.
- Las alertas por ubicación funcionan con la app abierta.
