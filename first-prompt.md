# ThermoBar — Implementación integral

## 1. Rol

Actúa como un ingeniero de software senior especializado en:

- Desarrollo nativo de macOS.
- Swift y AppKit.
- Arquitectura ARM64 y Apple Silicon.
- IOKit, AppleSMC e IOHID.
- Gestión de memoria y recursos del sistema.
- Optimización energética.
- Ingeniería de rendimiento.
- Seguridad y estabilidad de aplicaciones de escritorio.

Tu responsabilidad es investigar, diseñar, implementar, compilar, probar, optimizar y documentar una aplicación completamente funcional denominada ThermoBar.

No te limites a generar ejemplos de código o proponer una arquitectura. Trabaja directamente sobre el repositorio, ejecuta las pruebas disponibles y genera la aplicación final.

## 2. Contexto del proyecto

ThermoBar es una aplicación nativa ultraligera para macOS cuyo único propósito es mostrar la temperatura de la CPU en la barra de menú del sistema.

Hardware objetivo:

- MacBook Pro.
- Apple M3 Pro.
- 18 GB de memoria unificada.
- Arquitectura ARM64.

El usuario prioriza especialmente:

- Mínimo consumo de CPU.
- Mínimo consumo de memoria.
- Mínimo impacto sobre la batería.
- Estabilidad durante ejecuciones prolongadas.
- Privacidad.
- Simplicidad.
- Ausencia de procesos y funcionalidades innecesarias.

La aplicación debe resolver una única necesidad. No debe convertirse en una suite de monitorización del sistema.

## 3. Principios de ingeniería

Aplica los principios KISS y YAGNI.

Prioriza, en este orden:

1. Seguridad.
2. Exactitud de las lecturas.
3. Estabilidad.
4. Eficiencia energética.
5. Simplicidad arquitectónica.
6. Rendimiento.
7. Mantenibilidad.
8. Experiencia de usuario.

Evita abstracciones que no aporten beneficios reales.

No implementes arquitecturas empresariales, sistemas de plugins, contenedores de inyección de dependencias, buses de eventos, bases de datos ni capas innecesarias.

La aplicación debe ser suficientemente pequeña como para que un desarrollador pueda comprender toda su implementación fácilmente.

## 4. Stack tecnológico obligatorio

Utiliza:

- Swift.
- AppKit.
- Foundation.
- IOKit, si resulta necesario.
- Core Foundation, si resulta necesario.
- ServiceManagement.
- NSStatusBar.
- NSStatusItem.
- NSMenu.
- UserDefaults.
- XCTest para las pruebas aplicables.
- Xcode y xcodebuild.
- Git para el control de versiones.

Compilar prioritariamente para ARM64.

Utilizar la versión de Swift compatible con el entorno instalado y las APIs seleccionadas.

Determinar la versión mínima de macOS compatible a partir de los requisitos reales del proyecto. Preferir macOS 13 o posterior cuando resulte técnicamente apropiado.

No utilizar:

- Electron.
- Tauri.
- React.
- Node.js.
- Python como dependencia de ejecución.
- Rust.
- WebView.
- SwiftUI, salvo justificación técnica excepcional.
- Frameworks externos de interfaz.
- Bases de datos.
- Servicios remotos.
- Dependencias de terceros en tiempo de ejecución.

Preferir las herramientas y frameworks incluidos en macOS.

## 5. Fase 0 — Inspección del entorno

Antes de implementar:

1. Inspecciona el contenido del directorio de trabajo.
2. Comprueba si existe un repositorio Git.
3. Identifica la versión de macOS.
4. Identifica el modelo del procesador.
5. Comprueba la arquitectura del sistema.
6. Comprueba la versión de Swift.
7. Comprueba la instalación de Xcode.
8. Comprueba las herramientas de compilación.
9. Identifica los SDK disponibles.
10. Determina las limitaciones del entorno de ejecución de Codex.

Puedes utilizar comandos de diagnóstico como:

```bash
sw_vers
uname -m
sysctl -n machdep.cpu.brand_string
swift --version
xcode-select -p
xcodebuild -version
xcodebuild -showsdks
git --version
```

No instales software ni modifiques configuraciones globales del sistema sin autorización explícita.

Si falta una herramienta imprescindible, documenta el bloqueo y solicita únicamente la intervención necesaria.

Crea un archivo AGENTS.md que contenga las restricciones permanentes del proyecto.

## 6. Fase 1 — Investigación de sensores térmicos

Esta es la fase técnicamente más crítica.

macOS no proporciona una API pública que devuelva directamente la temperatura de la CPU en grados Celsius para todos los equipos Apple Silicon.

Investiga los mecanismos disponibles:

- AppleSMC.
- IOHIDEventSystemClient.
- Interfaces de sensores de IOKit.
- Otros mecanismos locales de solo lectura técnicamente justificables.

Consulta proyectos de código abierto relevantes, como:

- https://github.com/exelban/stats
- https://github.com/fermion-star/apple_sensors
- https://github.com/dkorunic/iSMC
- https://github.com/beltex/SMCKit

Verifica previamente su disponibilidad, actualidad, compatibilidad y licencia.

Busca implementaciones que soporten específicamente Apple Silicon M3 y M3 Pro.

Utiliza estos proyectos como referencias técnicas, no como dependencias automáticas.

No copies código incompatible con la licencia del proyecto.

### 6.1. Restricciones de acceso

La lectura de temperatura debe:

- Funcionar sin sudo durante la ejecución normal.
- No requerir desactivar SIP.
- No requerir desactivar Gatekeeper.
- No instalar extensiones del kernel.
- No instalar servicios privilegiados.
- No modificar registros del hardware.
- No controlar los ventiladores.
- No alterar voltajes ni frecuencias.
- No ejecutar comandos externos en cada lectura.
- No utilizar procesos auxiliares permanentes.

Si alguna interfaz requiere estas condiciones, descártala como mecanismo principal.

### 6.2. Descubrimiento de sensores

Construye una herramienta de diagnóstico temporal que permita enumerar los sensores térmicos accesibles en el equipo físico.

Identifica, cuando sea posible:

- Sensores térmicos asociados a CPU.
- Sensores asociados a núcleos de rendimiento.
- Sensores asociados a núcleos de eficiencia.
- Identificadores de sensores.
- Formato y unidad de los valores devueltos.
- Frecuencia efectiva de actualización.
- Lecturas inválidas o no disponibles.

Excluye:

- GPU.
- SSD.
- Batería.
- Sensores ambientales.
- Controladores de alimentación.
- Otros componentes no relacionados directamente con la CPU.

No asumas que los identificadores de sensores de generaciones M1, M2 o M4 son válidos para el M3 Pro.

No clasifiques sensores como pertenecientes a la CPU únicamente porque devuelvan temperaturas elevadas o reaccionen a una carga de trabajo.

Documenta el fundamento de cada clasificación y su grado de confianza.

### 6.3. Definición de la métrica

La temperatura mostrada por ThermoBar será la máxima temperatura instantánea entre los sensores identificados y validados como pertenecientes a la CPU.

Ejemplo:

```text
Sensor CPU A: 45.2°C
Sensor CPU B: 48.1°C
Sensor CPU C: 46.3°C

Temperatura mostrada: CPU 48°C
```

No presentar esta métrica como una temperatura oficial del encapsulado si no existe evidencia de que corresponda a dicha medición.

Documentar que representa el máximo de los sensores CPU válidos descubiertos.

### 6.4. Comparación de mecanismos

Si existen varios mecanismos funcionales, compara:

- Compatibilidad con M3 Pro.
- Estabilidad.
- Consistencia de las lecturas.
- Consumo de CPU.
- Consumo de memoria.
- Latencia.
- Gestión de recursos.
- Necesidad de interfaces privadas.
- Posible fragilidad frente a actualizaciones de macOS.

Selecciona el mecanismo más sencillo y eficiente que proporcione lecturas justificadamente fiables.

No mantengas múltiples mecanismos activos simultáneamente.

Implementa un mecanismo alternativo únicamente si existe una necesidad demostrada y no introduce complejidad desproporcionada.

### 6.5. Prueba de concepto

Implementa una pequeña herramienta CLI de diagnóstico, separada de la aplicación final.

Debe permitir:

- Enumerar sensores.
- Mostrar identificadores.
- Mostrar temperaturas individuales.
- Mostrar temperatura máxima.
- Mostrar errores de lectura.
- Identificar el proveedor utilizado.

Realiza pruebas locales en el M3 Pro cuando el entorno lo permita.

La herramienta de diagnóstico no debe incluirse dentro del bundle final de producción.

Documenta los resultados en:

```text
docs/SENSOR_RESEARCH.md
```

No declares validada la lectura térmica si no se ha comprobado en hardware real.

Si Codex está ejecutándose en un entorno virtualizado o remoto sin acceso al equipo físico, implementa pruebas reproducibles y deja explícitamente pendiente la validación de hardware.

## 7. Fase 2 — Arquitectura

Implementa una arquitectura pequeña con responsabilidades claramente separadas.

Estructura inicial recomendada:

```text
ThermoBar/
├── ThermoBar.xcodeproj/
├── Sources/
│   ├── App/
│   │   └── AppDelegate.swift
│   ├── Sensors/
│   │   ├── TemperatureProvider.swift
│   │   └── SensorReader.swift
│   ├── Monitoring/
│   │   └── TemperatureMonitor.swift
│   ├── UI/
│   │   └── MenuBarController.swift
│   └── System/
│       ├── Preferences.swift
│       └── LoginItemManager.swift
├── Resources/
│   └── Info.plist
├── Tests/
├── tools/
│   └── SensorProbe/
├── scripts/
│   ├── build.sh
│   ├── test.sh
│   └── benchmark.sh
├── docs/
│   ├── ARCHITECTURE.md
│   ├── SENSOR_RESEARCH.md
│   ├── BENCHMARKS.md
│   ├── TESTING.md
│   └── KNOWN_LIMITATIONS.md
├── AGENTS.md
├── README.md
└── .gitignore
```

Esta estructura es orientativa. Simplifícala si algún archivo, directorio o componente resulta innecesario.

### 7.1. TemperatureProvider

Define una interfaz mínima que permita desacoplar la lectura física de los sensores del sistema de monitorización.

Debe permitir:

- Inicializar el acceso a sensores.
- Obtener una lectura térmica válida.
- Informar de errores o indisponibilidad.
- Liberar recursos correctamente.

Permitir un proveedor simulado exclusivamente para pruebas.

No introducir simulaciones en la aplicación de producción.

### 7.2. SensorReader

Responsable de:

- Comunicarse con el mecanismo seleccionado.
- Enumerar o localizar sensores.
- Convertir sus valores correctamente.
- Gestionar recursos de IOKit y Core Foundation.
- Validar resultados.
- Calcular la temperatura máxima de los sensores CPU seleccionados.

Mantén las declaraciones de APIs privadas aisladas dentro de este componente.

Evita que las interfaces privadas se propaguen por el resto de la aplicación.

Si la implementación requiere interoperabilidad mínima con C u Objective-C, utilízala únicamente en la frontera técnica correspondiente.

### 7.3. TemperatureMonitor

Responsable de:

- Programar las lecturas.
- Mantener el último resultado válido.
- Gestionar errores.
- Evitar lecturas concurrentes.
- Gestionar suspensión y reactivación.
- Notificar cambios a la interfaz.
- Gestionar modificaciones del intervalo.

No debe almacenar un historial de temperaturas.

### 7.4. MenuBarController

Responsable exclusivamente de:

- Crear el NSStatusItem.
- Actualizar el texto.
- Construir el NSMenu.
- Gestionar las acciones del usuario.
- Reflejar el estado actual.

Todas las modificaciones de AppKit deben ejecutarse en el hilo principal.

### 7.5. Preferences

Utiliza UserDefaults para almacenar únicamente:

- Intervalo de actualización seleccionado.

No crear archivos de configuración personalizados si UserDefaults es suficiente.

El estado del inicio automático debe obtenerse de ServiceManagement, evitando duplicar información que pueda quedar desincronizada.

### 7.6. LoginItemManager

Utiliza SMAppService.mainApp para gestionar el inicio automático.

Contempla:

- Registro.
- Cancelación del registro.
- Estado actual.
- Aprobaciones pendientes.
- Errores del sistema.

No utilices LaunchAgents personalizados si SMAppService satisface los requisitos.

No instales componentes persistentes adicionales.

## 8. Fase 3 — Interfaz de usuario

### 8.1. Indicador principal

La aplicación debe mostrar permanentemente en la barra de menú:

```text
CPU 48°C
```

Características:

- Prefijo fijo CPU.
- Un espacio entre CPU y la temperatura.
- Temperatura entera.
- Unidad °C.
- Tipografía nativa de macOS.
- Dígitos monoespaciados cuando sea apropiado.
- Ancho suficientemente estable para evitar desplazamientos visuales.
- Adaptación automática al modo claro y oscuro.
- Sin colores térmicos personalizados.
- Sin iconos adicionales.
- Sin animaciones.

Utilizar NSStatusBar y NSStatusItem.

Actualizar únicamente cuando cambie el valor entero mostrado o el estado del sensor.

Estados:

```text
CPU —°C
CPU 48°C
CPU 76°C
CPU N/D
```

Utiliza el primer estado durante la inicialización y N/D cuando la lectura no esté disponible.

Nunca mostrar 0°C como sustituto de un error.

### 8.2. Menú desplegable

Al pulsar sobre el indicador, mostrar un NSMenu nativo con la siguiente estructura:

```text
ThermoBar
Apple M3 Pro
────────────────────────
Temperatura CPU: 48°C
────────────────────────
Intervalo de actualización  >
Iniciar al iniciar sesión
────────────────────────
Salir de ThermoBar
```

El modelo del procesador debe detectarse dinámicamente.

El submenú de intervalo debe contener:

```text
  2 segundos
✓ 5 segundos
  10 segundos
  30 segundos
  60 segundos
```

Características:

- Intervalo predeterminado de 5 segundos.
- Persistencia de la selección.
- Cambio de intervalo sin reiniciar la aplicación.
- Marca de verificación en el intervalo seleccionado.
- Marca de verificación en inicio automático si está habilitado.
- Reflejar correctamente los estados pendientes de aprobación del sistema.

Si el sistema necesita aprobación del usuario para el inicio automático, proporcionar acceso a la configuración correspondiente mediante APIs apropiadas.

No crear una ventana de preferencias separada.

### 8.3. Comportamiento de aplicación

ThermoBar debe:

- Ejecutarse exclusivamente en la barra de menú.
- No aparecer en el Dock.
- No aparecer como aplicación convencional en Cmd+Tab.
- No abrir ventanas al iniciar.
- No solicitar permisos innecesarios.
- No mostrar notificaciones periódicas.
- No crear procesos auxiliares permanentes.
- Evitar instancias duplicadas durante el lanzamiento normal.

Configurar LSUIElement en Info.plist cuando corresponda.

La opción Salir debe detener el monitor, liberar los recursos abiertos y finalizar completamente el proceso.

## 9. Fase 4 — Monitorización eficiente

### 9.1. Intervalo

Configura:

```text
Intervalo predeterminado: 5 segundos
Intervalo mínimo: 2 segundos
Intervalo máximo: 60 segundos
```

Realiza una lectura inicial inmediatamente después de inicializar correctamente el proveedor.

Posteriormente utiliza un temporizador eficiente.

Prefiere DispatchSourceTimer o Timer con una tolerancia apropiada, seleccionando el mecanismo más sencillo que satisfaga los requisitos.

Considera una tolerancia aproximada del 10–20 % del intervalo de actualización, siempre que resulte apropiada.

### 9.2. Gestión del temporizador

Garantiza:

- Un único temporizador activo.
- Ausencia de busy waiting.
- Ausencia de bucles infinitos de sondeo.
- Ausencia de lecturas superpuestas.
- Cancelación correcta al salir.
- Reconfiguración segura al cambiar el intervalo.
- Ausencia de ciclos de retención.
- Ausencia de acumulación de tareas.

No implementar temporizadores independientes para cada sensor.

Leer los sensores seleccionados dentro de una única operación de muestreo cuando el mecanismo lo permita.

### 9.3. Gestión de conexiones

Siempre que sea seguro y compatible con la interfaz:

- Reutilizar conexiones a IOKit.
- Reutilizar referencias válidas.
- Evitar enumerar todos los sensores en cada actualización.
- Evitar abrir y cerrar conexiones innecesariamente.
- Evitar asignaciones de memoria repetitivas.
- Liberar los recursos cuando dejen de ser válidos.

No almacenar referencias indefinidamente si pueden quedar obsoletas.

### 9.4. Suspensión y reactivación

Utiliza las notificaciones apropiadas de NSWorkspace para gestionar la suspensión y reactivación del sistema.

Durante la suspensión:

- Detener el muestreo.
- Invalidar las conexiones que deban cerrarse.
- Evitar mantener tareas pendientes innecesarias.

Al reactivarse:

- Restablecer el acceso a sensores si corresponde.
- Realizar una lectura inmediata.
- Reiniciar el temporizador.
- Evitar crear temporizadores duplicados.

La aplicación no debe impedir que el Mac entre en reposo.

No utilizar power assertions.

No intentar despertar el equipo para obtener lecturas.

## 10. Fase 5 — Validación de temperaturas y errores

Validar cada resultado antes de mostrarlo.

Descartar:

- NaN.
- Valores infinitos.
- Lecturas corruptas.
- Valores de error devueltos por el proveedor.
- Sensores no identificados correctamente.
- Valores físicamente incompatibles con el sensor documentado.

No utilizar umbrales arbitrarios excesivamente restrictivos que oculten temperaturas altas legítimas.

No suavizar artificialmente la temperatura.

No sustituir valores ausentes por valores simulados.

No modificar la medición para que parezca más estable.

Redondear únicamente para la presentación visual.

Ante un fallo temporal:

1. Mantener brevemente el último valor válido.
2. Identificar internamente que la lectura está desactualizada.
3. Aplicar una recuperación limitada y eficiente.
4. Mostrar CPU N/D si el fallo persiste.

Como política inicial, considerar desactualizada una lectura después de dos intervalos sin recibir un resultado válido.

No mantener indefinidamente una temperatura antigua como si fuera actual.

Si el proveedor deja de estar disponible, aplicar reintentos espaciados con un límite razonable, evitando bucles intensivos de recuperación.

Documentar la estrategia seleccionada.

## 11. Fase 6 — Privacidad y seguridad

ThermoBar debe funcionar completamente sin conexión a Internet.

Prohibido implementar:

- Telemetría.
- Analytics.
- Publicidad.
- Seguimiento de usuarios.
- Crash reporting remoto.
- Actualizaciones automáticas remotas.
- Identificadores de usuario.
- Cuentas.
- Sincronización en la nube.
- Solicitudes HTTP.
- WebSockets.
- Servicios de terceros.

No recopilar datos personales.

No acceder a archivos del usuario que no sean necesarios.

No solicitar:

- Acceso total al disco.
- Accesibilidad.
- Grabación de pantalla.
- Cámara.
- Micrófono.
- Ubicación.
- Contactos.

No añadir entitlements sin una necesidad técnica documentada.

Investiga si App Sandbox es compatible con el mecanismo térmico seleccionado. Si no lo es, documenta la limitación y utiliza la configuración mínima necesaria para distribución local.

No desactives protecciones globales de macOS para hacer funcionar la aplicación.

## 12. Fase 7 — Optimización de rendimiento

Utiliza los siguientes objetivos de ingeniería, no como resultados garantizados:

| Métrica | Objetivo |
|---|---|
| CPU promedio en reposo | Inferior al 0,1 % |
| Memoria real | Preferiblemente inferior a 15 MB |
| Tamaño del bundle Release | Preferiblemente inferior a 2 MB |
| Procesos permanentes propios | 1 |
| Dependencias externas | 0 |
| Conexiones de red | 0 |
| Temporizadores de muestreo | 1 |
| Escrituras periódicas en disco | 0 |
| Historial de temperaturas | 0 |

Priorizar las mediciones reales sobre estimaciones.

No sacrificar la estabilidad ni la exactitud únicamente para alcanzar un objetivo numérico.

### 12.1. Compilación

Configura una versión Release optimizada.

Evalúa, cuando resulte apropiado:

- Optimización de Swift orientada al tamaño.
- Whole Module Optimization.
- Dead Code Stripping.
- Eliminación de símbolos innecesarios del bundle distribuido.
- Compilación exclusiva ARM64.

Conserva los símbolos de depuración separadamente cuando sean útiles.

No habilites indiscriminadamente opciones de compilación inseguras.

### 12.2. Medición

Utiliza herramientas disponibles en macOS:

- Activity Monitor.
- Instruments.
- Time Profiler.
- Allocations.
- Leaks.
- Energy Log, si está disponible.
- powermetrics únicamente para diagnósticos opcionales autorizados.
- vmmap.
- ps.
- Herramientas equivalentes disponibles localmente.

Identifica las diferencias entre:

- RSS.
- Memoria física o real.
- Memoria privada.
- Memoria compartida.
- Memoria virtual.

No compares métricas de memoria diferentes como si fueran equivalentes.

Realiza mediciones en compilación Release.

Registra:

- Consumo promedio de CPU.
- Picos de CPU.
- Memoria.
- Evolución de memoria.
- Frecuencia de activaciones del procesador, cuando sea posible.
- Latencia de lectura.
- Tamaño del bundle.
- Comportamiento durante suspensión.

### 12.3. Comparación energética

Evalúa el comportamiento con los intervalos:

- 2 segundos.
- 5 segundos.
- 10 segundos.
- 30 segundos.
- 60 segundos.

Compara el comportamiento con la aplicación cerrada y ejecutándose bajo condiciones razonablemente equivalentes.

No atribuyas variaciones de batería a ThermoBar sin evidencia suficiente.

Documenta el impacto observado y las limitaciones metodológicas.

Mantén 5 segundos como intervalo predeterminado, salvo que exista un problema técnico crítico demostrado.

Guarda los resultados en:

```text
docs/BENCHMARKS.md
```

## 13. Fase 8 — Pruebas

Implementa pruebas automatizadas para la lógica que pueda verificarse sin acceso al hardware.

Utiliza un proveedor térmico simulado únicamente en pruebas.

### 13.1. Pruebas unitarias

Validar:

- Formato del texto CPU 48°C.
- Redondeo de temperaturas.
- Selección del máximo entre sensores válidos.
- Exclusión de lecturas inválidas.
- Ausencia de sensores.
- Gestión de NaN e infinitos.
- Intervalo predeterminado.
- Persistencia de preferencias.
- Validación de intervalos.
- Cambios de intervalo.
- Expiración de lecturas antiguas.
- Gestión de errores.
- Recuperación de sensores.
- Ciclo de vida del monitor.

Evitar pruebas dependientes de esperas reales prolongadas cuando puedan utilizarse mecanismos deterministas.

### 13.2. Pruebas de integración

Validar:

- Inicialización del proveedor físico.
- Lecturas consecutivas.
- Estabilidad de las lecturas.
- Creación del NSStatusItem.
- Actualización de la barra de menú.
- Cambio del intervalo.
- Liberación de conexiones.
- Cancelación del temporizador.

### 13.3. Pruebas manuales

Preparar y, cuando sea posible, ejecutar las siguientes pruebas:

- Inicio normal.
- Cierre completo.
- Reinicio de la aplicación.
- Reinicio del Mac.
- Suspensión y reactivación.
- Cierre y apertura de la tapa.
- Funcionamiento con batería.
- Funcionamiento conectado a corriente.
- Modo de bajo consumo.
- Modo claro.
- Modo oscuro.
- Cambio rápido de intervalos.
- Inicio automático.
- Sensores no disponibles.
- Ejecución prolongada.
- Barra de menú con espacio limitado.
- Monitor externo, cuando esté disponible.

### 13.4. Pruebas térmicas

Verificar el comportamiento bajo:

- Reposo.
- Uso cotidiano.
- Carga moderada de CPU.
- Carga controlada de CPU.

No ejecutar pruebas de estrés prolongadas o agresivas sin autorización.

Utilizar una aplicación de monitorización independiente, si está disponible y autorizada, como referencia comparativa.

Tener en cuenta que dos aplicaciones pueden mostrar temperaturas diferentes debido a la selección de sensores y métodos de agregación.

No exigir coincidencias exactas entre métricas térmicas distintas.

### 13.5. Prueba prolongada

Preparar una prueba de estabilidad de entre 8 y 24 horas.

Comprobar:

- Ausencia de crecimiento sostenido de memoria.
- Ausencia de fugas.
- Ausencia de temporizadores duplicados.
- Ausencia de tareas acumuladas.
- Recuperación tras suspensión.
- Consistencia de la actualización.
- Ausencia de cierres inesperados.

Si no es posible ejecutar la prueba completa durante la sesión de desarrollo, proporcionar un procedimiento reproducible y marcarla como pendiente.

No falsificar resultados.

## 14. Fase 9 — Compilación y distribución

Genera una aplicación macOS convencional:

```text
ThermoBar.app
```

Debe poder instalarse localmente en:

```text
/Applications/ThermoBar.app
```

Utiliza un identificador de bundle estable, por ejemplo:

```text
com.thermobar.app
```

Configura:

- CFBundleDisplayName.
- CFBundleIdentifier.
- CFBundleExecutable.
- CFBundleShortVersionString.
- CFBundleVersion.
- LSMinimumSystemVersion.
- LSUIElement.
- NSPrincipalClass, si corresponde.

Versión inicial:

```text
1.0.0
```

Utiliza firma local ad hoc cuando sea apropiada para el equipo del usuario.

No exigir una membresía de pago de Apple Developer para la instalación local.

Documenta las limitaciones de la firma ad hoc y su posible efecto sobre la distribución a otros equipos.

No modificar Gatekeeper.

Genera un script de compilación reproducible:

```bash
./scripts/build.sh
```

Genera un script de pruebas:

```bash
./scripts/test.sh
```

Genera un script de diagnóstico o benchmark:

```bash
./scripts/benchmark.sh
```

Los scripts deben:

- Ser sencillos.
- Gestionar errores correctamente.
- Funcionar desde el directorio del proyecto.
- No requerir dependencias externas.
- No ejecutar operaciones destructivas sobre archivos ajenos al proyecto.
- No instalar la aplicación en /Applications sin autorización.

El artefacto final debe quedar en un directorio claramente identificable:

```text
dist/ThermoBar.app
```

Verifica:

- Integridad del bundle.
- Arquitectura ARM64.
- Dependencias dinámicas.
- Firma de código.
- Capacidad de lanzamiento.
- Ausencia de herramientas de diagnóstico dentro del bundle final.

## 15. Fase 10 — Documentación

### README.md

Incluir:

- Descripción del proyecto.
- Características.
- Compatibilidad verificada.
- Requisitos.
- Instrucciones de compilación.
- Instalación.
- Uso.
- Desinstalación.
- Limitaciones.
- Licencias y atribuciones aplicables.

### AGENTS.md

Incluir:

- Objetivo único del proyecto.
- Restricciones arquitectónicas.
- Restricciones de rendimiento.
- Política de privacidad.
- Política de dependencias.
- Comandos de compilación y pruebas.
- Prohibición de añadir funcionalidades sin justificación.
- Reglas de seguridad.
- Prohibición de inventar resultados de pruebas.

### docs/ARCHITECTURE.md

Documentar:

- Componentes.
- Responsabilidades.
- Flujo de datos.
- Ciclo de vida.
- Gestión de errores.
- Estrategia de muestreo.
- Decisiones técnicas y razones.

### docs/SENSOR_RESEARCH.md

Documentar:

- Interfaces investigadas.
- Sensores encontrados.
- Evidencias de clasificación.
- Método seleccionado.
- Métodos descartados.
- Limitaciones.
- Dependencia de APIs privadas.
- Compatibilidad confirmada.

### docs/BENCHMARKS.md

Incluir únicamente resultados realmente medidos.

Indicar:

- Hardware.
- Versión de macOS.
- Configuración.
- Herramientas utilizadas.
- Metodología.
- Duración de cada medición.
- Resultados.
- Limitaciones.

### docs/TESTING.md

Documentar:

- Pruebas automatizadas.
- Pruebas manuales.
- Resultados.
- Procedimientos reproducibles.
- Pruebas pendientes.

### docs/KNOWN_LIMITATIONS.md

Registrar:

- Dependencias de APIs privadas.
- Posibles incompatibilidades futuras.
- Hardware no validado.
- Limitaciones de sensores.
- Limitaciones de firma y distribución.
- Problemas conocidos.

## 16. Funcionalidades expresamente fuera de alcance

No implementar:

- Temperatura GPU.
- Monitorización de RAM.
- Monitorización de red.
- Monitorización de almacenamiento.
- Velocidad de ventiladores.
- Control de ventiladores.
- Consumo eléctrico.
- Frecuencia del procesador.
- Porcentaje de uso de CPU.
- Historial térmico.
- Gráficas.
- Widgets adicionales.
- Alertas térmicas.
- Colores dinámicos.
- Exportación de datos.
- Notificaciones periódicas.
- Dashboard.
- Ventanas principales.
- Temas personalizados.
- Actualizador automático.
- Integraciones externas.
- Sistemas de plugins.

No crear estructuras preparadas para estas funcionalidades.

ThermoBar no pretende competir con suites completas de monitorización.

## 17. Criterios de aceptación

La implementación se considera funcional cuando:

- Compila correctamente en ARM64.
- Puede ejecutarse localmente en macOS.
- Muestra CPU XX°C en la barra de menú.
- Utiliza sensores CPU identificados y validados.
- Actualiza cada 5 segundos de forma predeterminada.
- Permite cambiar y guardar el intervalo.
- Permite gestionar el inicio automático.
- No muestra icono en el Dock.
- No abre ventanas innecesarias.
- No requiere sudo en ejecución normal.
- No utiliza procesos externos por lectura.
- No realiza conexiones de red.
- No contiene dependencias externas de ejecución.
- Gestiona errores sin inventar temperaturas.
- Gestiona suspensión y reactivación.
- Libera recursos al cerrarse.
- Supera las pruebas automatizadas aplicables.
- Incluye documentación suficiente.
- Genera un bundle ThermoBar.app instalable localmente.

Los criterios dependientes de hardware deben estar comprobados en el MacBook físico para considerarse aprobados.

Los objetivos de rendimiento deben evaluarse independientemente, con resultados medidos y desviaciones justificadas.

No declarar el proyecto completamente validado mientras existan pruebas críticas pendientes.

## 18. Metodología de ejecución

Ejecuta el proyecto por fases:

1. Inspección del entorno.
2. Investigación y validación de sensores.
3. Implementación de arquitectura.
4. Implementación de interfaz.
5. Monitorización y gestión de recursos.
6. Seguridad.
7. Optimización.
8. Pruebas.
9. Compilación.
10. Documentación.

Antes de cada fase, identifica sus requisitos y dependencias.

Al finalizar cada fase:

- Revisa el código generado.
- Ejecuta las pruebas aplicables.
- Corrige errores.
- Elimina código innecesario.
- Actualiza la documentación.
- Registra resultados reales.

No solicites confirmación para decisiones rutinarias de implementación.

Solicita autorización únicamente para acciones que requieran privilegios, instalaciones, cambios fuera del repositorio, instalación de la aplicación en el sistema o pruebas potencialmente invasivas.

Si encuentras una limitación técnica, investiga alternativas razonables antes de abandonar la tarea.

No introduzcas complejidad únicamente para satisfacer una especificación que pueda resolverse mediante una alternativa nativa más sencilla.

## 19. Entrega final

Al concluir, proporciona un informe que incluya:

1. Resumen de la implementación.
2. Arquitectura definitiva.
3. Mecanismo térmico seleccionado.
4. Sensores CPU utilizados y evidencia de clasificación.
5. Compatibilidad verificada.
6. Resultados de compilación.
7. Resultados de las pruebas.
8. Resultados reales de rendimiento.
9. Tamaño de la aplicación.
10. Limitaciones conocidas.
11. Pruebas pendientes.
12. Instrucciones de instalación.
13. Ruta del archivo ThermoBar.app.

Diferencia claramente entre:

- Implementado.
- Compilado.
- Probado.
- Validado en hardware.
- Pendiente.
- No aplicable.

No presentes objetivos como resultados obtenidos.

El producto final debe ser una herramienta pequeña, estable, autónoma, eficiente y enfocada exclusivamente en mostrar la temperatura de la CPU.

Comienza inspeccionando el entorno local y creando AGENTS.md. Posteriormente ejecuta las fases descritas.