# Limitaciones

- AppleSMC es una interfaz privada: ABI, claves y disponibilidad pueden cambiar.
- Solo Apple M3 Pro habilitado. macOS mínimo 13 por SMAppService, pero ejecución
  observada únicamente en el host que reporta macOS 27.2.1. No extrapolar soporte.
- Grupos de probes CPU, sin atribución a cada núcleo ni lectura oficial de paquete.
  Validación de acceso/valores reales realizada; exactitud externa pendiente.
  La semántica temporal de los probes y sus máximos internos no está certificada.
- El máximo secuencial no es una captura atómica de todos los sensores. Su unidad
  es °C; no hay suavizado. Lecturas parciales válidas contribuyen aunque otro
  sensor falle. La ausencia total activa recuperación y caducidad.
- Sin App Sandbox; solo lectura, sin root ni entitlements adicionales.
- Firma ad hoc local, sin notarización/Developer ID. Otros equipos pueden pedir
  aprobación de macOS o rechazar la ejecución según su política. No desactivar
  Gatekeeper. Inicio automático con firma ad hoc requiere validación manual.
- Objetivo preferido de memoria <15 MB excedido en la muestra: physical footprint
  17.597.400 bytes (16,78 MiB), pico vmmap 18.5M. RSS ~77–78 MiB es otra métrica.
- Objetivo CPU <0.1% no alcanzado en captura final: ~0,45 % por CPU acumulada
  en 60,32 s; falta perfilado y medición en ventanas largas.
- Sin medición energética concluyente, ni prueba de 8–24 h completada.
- Menú, modos claro/oscuro, reposo, reinicio y login requieren revisión manual.

- No se certifica ausencia de fugas/carreras: leaks tiene inspección restringida
  del Release; ASan se bloquea y TSan falla al inicializar en este host, antes de
  ejecutar código del proyecto. UBSan y análisis estático sí completaron.
- Cerrar es asíncrono y Salir espera a liberar la conexión. Una llamada IOKit
  bloqueada dentro del kernel no puede cancelarse: main permanece libre, pero
  la finalización de esa llamada puede retrasar el cierre completo.
- No se encontró una clasificación errónea demostrada entre las 46 claves; su
  atribución sigue siendo moderada y no equivale a una garantía oficial de Apple.
