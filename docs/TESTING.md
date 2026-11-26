# Pruebas tras auditoría — 26 noviembre 2026

## Resultados reales

`THERMOBAR_HARDWARE_TESTS=1 ./scripts/test.sh -Xswiftc -strict-concurrency=complete`:
**17 XCTest, 0 fallos, 0 omitidas**, 2.201 s de ejecución en la corrida final.
Compilación sin advertencias Swift de concurrencia. Evidencia íntegra de esa
corrida en audit-evidence/tests-final.log. Las seis pruebas anteriores también
constaban aprobadas en sus logs; su cobertura era insuficiente para los casos
nuevos, no se encontró que aquellos resultados hubieran sido inventados.

- 7 casos Core: formato/redondeo/NaN/altas legítimas, máximo vacío/inválidos,
  preferencias y todos los intervalos, caducidad/reloj, backoff saturado y
  recuperación, estados de login sin cambiar el sistema y exclusiones del mapa.
- 6 del monitor: stop no bloquea main con lectura retenida; resultado cancelado
  no llega; 500 cambios coalescen sin solapar; reposo/despertar simulados cierran
  y reabren en orden; un segundo disparo real no repite callback sin cambio;
  NaN rechazado/recuperación; intervalo inválido y liberación débil del monitor.
- 3 del decodificador: flt little-endian, sp78 firmado/big-endian, ui32,
  límites y datos/tipos/tamaños no válidos, NaN e infinito, clave corta sin IOKit.
- 1 física: 20 lecturas consecutivas y cierre/reapertura reales de AppleSMC en
  Apple M3 Pro. Máximo de las muestras 76.296875 °C, sin variación en 108.231 ms
  incluyendo descubrimiento. Esto verifica acceso y reconexión; no exactitud
  absoluta, tasa de refresco ni estabilidad térmica prolongada.

Además, el arnés C de scripts/test.sh usa un IOKit simulado **solo en Tests** y
UBSan: propiedad del diccionario/servicio/conexión, error de apertura, comandos
exclusivamente de lectura, offsets, errores kernel/SMC y respuestas de 0/79/81
bytes. Aprobado. El mismo decodificador se usa en producción. Analizador estático
Clang con -Wall -Wextra -Werror: sin diagnósticos. El mínimo es macOS 13 en el
Mach-O, arquitectura solo ARM64, plist y firma ad hoc verificadas.

## Limitaciones de herramientas, sin resultados ficticios

- ASan: el arnés no llegó a main; se bloqueó en inicialización del runtime entre
  get_dyld_hdr, malloc y AsanInitInternal. Se detuvo solo ese proceso. Stack en
  audit-evidence/asan-runtime.txt. No es una prueba ASan aprobada.
- TSan: compilación instrumentada correcta y sin advertencias de concurrencia;
  ejecución terminó con señal 11 antes de los tests. El crash de macOS muestra
  SlotLock/Release/InitializePlatform de libclang_rt.tsan_osx_dynamic.dylib durante
  inicialización de libSystem/dyld, sin frames del proyecto. Resumen en
  audit-evidence/tsan-crash-summary.json. No acredita ausencia de carreras.
- leaks: inspección Release restringida por macOS. Que imprima cero fugas bajo
  esa advertencia no demuestra ausencia de fugas. No se añadió get-task-allow,
  no se debilitó la firma ni se pidió root para forzar la inspección.

## Reproducir

```sh
./scripts/build.sh
./scripts/test.sh                         # prueba física omitida explícitamente
THERMOBAR_HARDWARE_TESTS=1 ./scripts/test.sh -Xswiftc -strict-concurrency=complete
swift run SensorProbe --all
open dist/ThermoBar.app
./scripts/benchmark.sh 13                 # 13 muestras cubren aproximadamente 60 s
```

No usar sudo. ASan se puede solicitar mediante THERMOBAR_C_SANITIZERS en un host
compatible; en este host no se considera utilizable. Para reintentar TSan en un
entorno compatible: `swift test --arch arm64 --sanitize thread`. Los fallos de
herramientas anteriores están conservados en build/audit (no versionado); el
resumen y las pruebas finales se guardan en docs/audit-evidence.

## Pendiente manual

Confirmar visualmente texto, menú y checkmarks, ausencia de Dock/Cmd+Tab,
claro/oscuro, espacio limitado y monitor externo. Cambiar todos los intervalos y
reabrir app para confirmar la persistencia en el bundle real. Habilitar/deshabilitar
login, aprobar/cancelar pendiente desde /Applications y reiniciar Mac. No se
modificó el registro real de inicio durante la auditoría.

Dormir/despertar y cerrar/abrir tapa con batería, corriente y bajo consumo. La
simulación de ciclo de vida no es una prueba física de reposo. Validar temperaturas
con referencia independiente y métrica comparable durante reposo, uso cotidiano y
carga moderada autorizada; no se hizo estrés. Los probes internos pueden tener
retención o gating que la plausibilidad numérica no detecta.

## Estabilidad 8–24 h (pendiente)

Con Release abierto, `./scripts/benchmark.sh 8641 > build/soak.txt` para una ventana
de 12 h entre primera y última muestra (5761 para 8 h, 17280 da casi 24 h).
Anotar suspensiones, intervalos y alimentación. El script no impide reposo;
los tiempos reales pueden alargarse. El log es externo y no es historial térmico
dentro de la app. Comparar RSS y physical footprint; usar Allocations/Leaks en
un entorno donde la inspección esté permitida y distinguir carga inicial de
crecimiento sostenido. Confirmar recuperación, un proceso y un timer. No hay
resultado de soak final ni certificado de ausencia de fugas/carreras.

## Modo manual

La prueba `testManualReadsOnlyOnRequestAndMarksStale` comprueba que iniciar el
modo no lee, que la solicitud produce `CPU 48°C*` y que no hay lecturas
adicionales durante 2,3 segundos. Corrida: 18 pruebas, 17 aprobadas y una prueba
de hardware omitida; la corrida física anterior aprobó las 17 pruebas existentes.
