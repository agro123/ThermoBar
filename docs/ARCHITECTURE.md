# Arquitectura tras auditoría

Swift/AppKit, ARM64, mínimo compilado macOS 13 (ServiceManagement). Sin librerías
externas, red, historial, procesos por muestra ni servicios privilegiados.

- AppDelegate: NSStatusItem/NSMenu, preferencias y notificaciones de NSWorkspace.
  Aislado en MainActor; el nombre del procesador se obtiene una vez. Solo cambia
  texto visible cuando cambia el entero o el estado. No hay ventana al iniciar.
- TemperatureMonitor: estado y único DispatchSourceTimer en MainActor. Timer de
  **un disparo** con tolerancia de hasta 20%; se rearma después de cada resultado.
  Hay como máximo una lectura pendiente en la cola serial utility del proveedor.
- ProviderAccess: frontera privada de transferencia entre actores/colas. Es la
  única clase @unchecked Sendable; mantiene el proveedor privado y exige su cola
  con dispatchPrecondition. No declara SensorReader concurrente.
- ReadingState: última lectura y tiempo monotónico; caduca a dos intervalos.
  RetryPolicy: reintentos deterministas, sin guardar historial ni lanzar tareas.
- SensorReader: selección M3 Pro, metadatos por conexión y máximo acumulado sin
  arrays temporales en el camino de producción. readings() solo para diagnóstico.
- SMC.c: ABI AppleSMC privada aislada, read-only. Tamaño y offsets comprobados,
  errores kernel/SMC y formatos validados, decodificador puro compartido con tests.
- Preferences: único valor UserDefaults, intervalo 2/5/10/30/60 s, predeterminado 5.
- LoginItemManager: estado de SMAppService.mainApp; pendiente permite Ajustes y
  cancelación, sin duplicar registro en UserDefaults ni crear LaunchAgents.

Flujo: deadline → lectura serial en background → resultado con tiempo de fin de
lectura → validación/caducidad → redondeo → callback main solo si cambia texto.
No se encola otra lectura hasta consumir el resultado anterior en main. Un token
invalida resultados anteriores al cambio de intervalo, reposo o cierre. Cambios
rápidos coalescen en una lectura inicial del intervalo más reciente; no crean
una cola de lecturas. Si el proveedor entrega NaN como éxito, se trata como fallo.

Tras los primeros dos errores se reintenta al intervalo normal. Desde el tercero
se espera al menos 30 s (60 si se eligió 60). El timer solo despierta antes si hay
una lectura válida que deba caducar; después espera al siguiente reintento. No
mantiene ticks frecuentes que únicamente comprueben backoff. El contador de
fallos satura en tres. Una lectura bloqueada caduca el valor anterior una vez y
aparca el timer hasta que termine, sin trabajo acumulado ni busy waiting.

stop cancela el timer/invalida resultados inmediatamente y encola close después
de la lectura activa; no espera IOKit en main. NSWorkspace willSleep llama stop;
didWake restablece texto inicial y hace una lectura inmediata cuando finalice la
operación anterior. No hay power assertions. No es posible cancelar desde aquí
un IOConnectCallStructMethod ya bloqueado dentro del kernel. Cerrar el acceso
espera a su retorno en background. Salir usa terminateLater y responde al sistema
cuando se completó close, antes de eliminar observers/status item y terminar.
La ejecución real de reposo/reactivación sigue pendiente de prueba manual.

Timer y observers capturan weak self. Las lecturas mantienen self temporalmente
hasta consumir el resultado; no forman un ciclo permanente. El delegado se
conserva explícitamente durante app.run(). deinit encola el cierre serial final.

Release conserva -Osize, whole-module, dead stripping y dSYM separado. build.sh
crea un bundle nuevo con lista explícita de archivos, strip seguido de firma ad
hoc y verificación. El diagnóstico y tests nunca se empaquetan. App Sandbox
permanece deshabilitado por la interfaz AppleSMC no documentada; no se añadieron
entitlements ni se modificaron protecciones globales. Mínimo compilado no equivale
a ejecución validada en todas las versiones de macOS.

El intervalo 0 representa modo manual en UserDefaults. Al seleccionarlo se
cancela el temporizador y se muestra N/D hasta abrir el menú. La lectura se
realiza en la misma cola serial, sin tareas superpuestas, y se marca siempre con
asterisco como última lectura potencialmente desactualizada. Dormir cierra la
conexión; despertar restaura N/D sin leer hasta el siguiente clic.
