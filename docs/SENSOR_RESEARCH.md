# Investigación térmica — 26 noviembre 2026

Equipo observado mediante sysctl fuera del sandbox: Apple M3 Pro, ARM64.
El host informa macOS 27.2.1 (26B131), Xcode 26.1.1, SDK macOS 26.1,
Swift 6.2.1. Se preservan esas versiones tal como las devolvieron las herramientas.

## Referencias y límites

- [Stats](https://github.com/exelban/stats), MIT, proyecto activo. Su
  [tabla M3](https://github.com/exelban/stats/blob/master/Modules/Sensors/values.swift)
  identifica Te05/Te0L/Te0P/Te0S y Tf04… como CPU. Comprobación local: solamente
  Te05/Te0P/Te0S de esa lista estaban presentes. No basta para M3 Pro completo.
  El primer prototipo leyó 56.41/57.11/56.56 °C, máximo 57.11 °C; esa selección
  incompleta fue reemplazada. No reutilizar mapas genéricos de otras generaciones.
- [iSMC](https://github.com/dkorunic/iSMC), GPL-3.0, activo y con evidencia
  específica M3 Pro. Se consultaron hechos de clasificación y se escribió una
  implementación independiente: no se incorporó código GPL ni su tabla generada.
  [Investigación](https://github.com/dkorunic/iSMC/blob/master/CLAUDE.md) y
  [datos por SKU](https://github.com/dkorunic/iSMC/blob/master/src/temp.txt)
  vinculan grupos CPU a índices firmware ftP/ftE y capturas de M3 Pro. La respuesta
  a carga aporta evidencia complementaria; no es el único fundamento.
- [SMCKit](https://github.com/beltex/SMCKit), MIT, referencia histórica de AppleSMC;
  no constituye validación de Apple Silicon M3 Pro. No se incorporó su código.
- [apple_sensors](https://github.com/fermion-star/apple_sensors), enfocado M1/HID;
  API GitHub informa última actualización de código 2023-02-04, license=null.
  No se asume permiso de reutilización y no se incorporó código.

## Selección definitiva

El conjunto está limitado por identidad exacta `Apple M3 Pro`, sin inferencia
por prefijos ni por temperatura. Los identificadores son hechos de interfaz,
no nombres oficiales de Apple ni equivalencias demostradas con núcleos concretos.

| Grupo | Identificadores incluidos | Confianza |
|---|---|---|
| CPU eficiencia | Te04 Te05 Te06; Te0G Te0H Te0I; Te0R Te0S Te0T; Te0P | Moderada: índice firmware + evidencia específica del SKU; Te0P es derivado pero sigue disponible cuando otro probe duerme |
| CPU rendimiento | Tp04 Tp05 Tp06; Tp0C Tp0D Tp0E; Tp0K Tp0L Tp0M; Tp0R Tp0S Tp0T; Tp0U Tp0V Tp0W; Tp0a Tp0b Tp0c; Tp0g Tp0h Tp0i; Tp0m Tp0n Tp0o; Tp16 Tp17 Tp18; Tp1E Tp1F Tp1G; Tp1I Tp1J Tp1K; Tp1Q Tp1R Tp1S | Moderada: doce grupos indexados ftP del M3 Pro, sin atribución por núcleo |

Se excluyen Te0U/Te0V (aliases/derivados), máximos de bancos duplicados,
Tp0u–Tp0w y Tp0y–Tp10 (probes de cluster ambiguos, calentados por GPU), todas
las familias GPU/SSD/PMU/batería y cualquier clave no incluida explícitamente.
Todos los probes incluidos aportan al máximo si son válidos. No es temperatura
oficial del encapsulado, promedio, ni garantía de cobertura de cada núcleo.

Formato observado: `flt ` (0x666c7420), float IEEE754 little-endian, °C.
También se admite sp78 big-endian signed 8.8 solo en claves seleccionadas.
Se rechazan tipos desconocidos, errores SMC, cero/sentinela, negativos, NaN,
infinito y >150 °C. El límite superior amplio es una política de plausibilidad,
no una especificación publicada por Apple; no demuestra exactitud del sensor.

## Mecanismos

AppleSMC elegido: lectura sin sudo, una conexión persistente, no procesos por
muestra. Prueba real: apertura y lectura exitosa sin privilegios de administrador.
El permiso de Codex es para salir de su sandbox, no elevación root.
IOHIDEventSystemClient requiere símbolos privados y selección de servicios;
no se añade proveedor alternativo porque AppleSMC ya funciona. IORegistry se
inspeccionó en diagnóstico: hay servicios PMU, que no se clasificaron como CPU.
No hay comparación de rendimiento SMC/HID medida; no se afirma superioridad.
Ambos dependen de interfaces sin contrato público para temperaturas.

La herramienta separada se ejecuta con:

```sh
swift run SensorProbe
swift run SensorProbe --all
```

`--all` enumera claves T, tipo, valor, error y pertenencia al conjunto; no
considera que todas las claves T sean temperaturas CPU. No se empaqueta en la app.
Resultados finales locales en SENSOR_PROBE.txt. Lecturas comprobadas en hardware;
exactitud absoluta y atribución física independiente siguen pendientes. No se
ha medido frecuencia interna de actualización del firmware ni consistencia bajo
carga controlada. La clasificación sigue dependiendo de ingeniería inversa.

## Revisión independiente en auditoría

Las 46 claves se contrastaron con la revisión inmutable
[96247fde65a436dcc6f5df35625220adc57cdd5f de iSMC](https://github.com/dkorunic/iSMC/blob/96247fde65a436dcc6f5df35625220adc57cdd5f/src/temp.txt).
La descarga de esa revisión se comparó byte a byte con la referencia consultada.
Hash y fecha en audit-evidence/sensor-reference.json. No se modificó la selección
para reducir artificialmente CPU, ni se adoptó el mapa genérico de otra generación.

No está demostrado que la semántica temporal interna de todos los probes sea
instantánea: las posiciones terceras de tripletes también se describen como
máximos en ingeniería inversa. Se afirma únicamente el máximo de valores
devueltos en una muestra secuencial, sin certificar retención interna, cobertura
física completa ni temperatura oficial del paquete. No hay fundamento suficiente
para retirar esos probes como si se hubiera demostrado que son incorrectos.

20 muestras y reconexión aprobadas en la auditoría verifican acceso. La lectura
real no valida por sí sola cada clasificación o la exactitud absoluta. Inventario
auditado en audit-evidence/sensor-probe-final.txt. El cronómetro de SensorProbe
ahora termina antes de imprimir y se etiqueta descubrimiento+muestra, no lectura
de estado estable. La conexión de enumeración se abre solo con --all y se cierra
antes de iniciar el lector. Riesgos y límites completos en AUDIT.md.
