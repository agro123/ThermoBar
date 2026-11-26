# ThermoBar

Aplicación nativa AppKit para mostrar `CPU 48°C` en la barra de menú. Muestra
el máximo de probes CPU identificados para Apple M3 Pro; no una temperatura
oficial del encapsulado. Sin red, telemetría, historial ni dependencias externas.

Intervalo predeterminado 5 s, seleccionable 2/5/10/30/60 s y guardado en
UserDefaults. Inicio automático mediante ServiceManagement. Sin Dock ni ventanas
al iniciar; menú en español. Ante sensores ausentes muestra `CPU N/D`.

Requiere Apple Silicon, macOS 13+ y Xcode para compilar. Comprobado: compilación
ARM64, lanzamiento y lecturas reales en Apple M3 Pro, host macOS 27.2.1,
Xcode 26.1.1/Swift 6.2.1. Ver límites de validación en docs/TESTING.md.

```sh
./scripts/build.sh
./scripts/test.sh
open dist/ThermoBar.app
```

Abrir ThermoBar.xcodeproj para compilar en Xcode. Package.swift permite ejecutar
XCTest y la herramienta separada `swift run SensorProbe --all` sin dependencias.
La app final está en `dist/ThermoBar.app`, firmada ad hoc; diagnóstico fuera del
bundle. Los scripts no instalan software ni cambian configuraciones globales.
El sandbox de Codex puede requerir autorización para compilar/diagnosticar.

Instalación opcional: salir de la app y copiar ThermoBar.app a /Applications con
Finder. No se ha instalado automáticamente. Abrir desde esa ubicación antes de
habilitar inicio de sesión. Si requiere aprobación, el menú abre Ajustes del
Sistema. Para desinstalar: deshabilitar inicio automático, salir y eliminar la
app. Opcionalmente `defaults delete com.thermobar.app` elimina el intervalo.

La firma ad hoc no sustituye Developer ID/notarización para distribución a otros
Macs. No se requiere membresía de pago para compilar y usar localmente. No cambiar
Gatekeeper/SIP para ejecutarla.

Arquitectura y decisiones: docs/ARCHITECTURE.md. Sensores y evidencia:
docs/SENSOR_RESEARCH.md. Rendimiento: docs/BENCHMARKS.md.
Auditoría y correcciones: [docs/AUDIT.md](docs/AUDIT.md).
17 pruebas XCTest aprobadas, incluida lectura/reconexión física, más arnés C
con UBSan y análisis estático sin diagnósticos. Bundle Release ARM64: 124 KiB.
Captura auditada: ~0,45 % CPU en 60 s, physical footprint 16,78 MiB; objetivos
de <0,1 % CPU y <15 MB no alcanzados. No se afirma una mejora energética global.
Pruebas pendientes y procedimientos: docs/TESTING.md.
Limitaciones: docs/KNOWN_LIMITATIONS.md.

Referencias técnicas: Stats y SMCKit (MIT), iSMC (GPL-3.0), apple_sensors (sin
licencia detectada). No se incluyen dependencias ni código de esos proyectos;
se consultaron interfaces y hechos de clasificación. Como atribución de la
referencia inicial, se conserva la licencia MIT de Stats en Resources y bundle.
No se ha elegido licencia de publicación para el código propio del repositorio.

El menú de intervalo ofrece «Solo al hacer clic». En ese modo no hay lecturas
periódicas: abrir el menú solicita una lectura. El asterisco en `CPU 48°C*`
indica que es la última lectura y puede estar desactualizada. El modo se guarda
como preferencia; después de iniciar o despertar se muestra N/D hasta hacer clic.
