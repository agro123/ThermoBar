import AppKit
#if SWIFT_PACKAGE
import Core
#endif
import ServiceManagement
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
 private var item: NSStatusItem!
 private let preferences=Preferences()
 private let monitor=TemperatureMonitor(provider:SensorReader())
 private var observers=[NSObjectProtocol]()
 private var text="CPU —°C"
 private let processor = processorName()
 private let temperatureItem=NSMenuItem(title:"Temperatura CPU: —°C",action:nil,keyEquivalent:"")
 func applicationDidFinishLaunching(_ notification: Notification) {
  guard NSRunningApplication.runningApplications(withBundleIdentifier:"com.thermobar.app").count <= 1 else { NSApp.terminate(nil); return }
  item=NSStatusBar.system.statusItem(withLength:94)
  item.button?.font = .monospacedDigitSystemFont(ofSize:NSFont.systemFontSize,weight:.regular)
  item.button?.title=text
  let menu=NSMenu(); menu.delegate=self; item.menu=menu
  monitor.onChange = { [weak self] text in
   guard let self, self.text != text else { return }
   self.text=text; self.item.button?.title=text
   self.temperatureItem.title="Temperatura CPU: " + text.dropFirst(4)
  }
  let center=NSWorkspace.shared.notificationCenter
  observers.append(center.addObserver(forName:NSWorkspace.willSleepNotification,object:nil,queue:.main) { [weak self] _ in MainActor.assumeIsolated { self?.monitor.stop() } })
  observers.append(center.addObserver(forName:NSWorkspace.didWakeNotification,object:nil,queue:.main) { [weak self] _ in
   MainActor.assumeIsolated {
    guard let self else { return }; self.item.button?.title="CPU —°C"; self.text="CPU —°C"; self.temperatureItem.title="Temperatura CPU: —°C"; self.monitor.start(interval:self.preferences.interval)
   }
  })
  monitor.start(interval:preferences.interval)
 }
 func menuWillOpen(_ menu: NSMenu) {
  if preferences.interval == 0 { monitor.readManually() }
  menu.removeAllItems()
  for title in ["ThermoBar",processor] { let row=NSMenuItem(title:title,action:nil,keyEquivalent:""); menu.addItem(row) }
  menu.addItem(.separator()); menu.addItem(temperatureItem)
  if preferences.interval == 0 { menu.addItem(NSMenuItem(title:"* Última lectura; puede estar desactualizada",action:nil,keyEquivalent:"")) }
  menu.addItem(.separator())
  let intervals=NSMenuItem(title:"Intervalo de actualización",action:nil,keyEquivalent:"")
  let submenu=NSMenu()
  for seconds in Preferences.intervals {
   let row=NSMenuItem(title:"\(seconds) segundos",action:#selector(changeInterval(_:)),keyEquivalent:"")
   row.target=self; row.tag=seconds; row.state=seconds==preferences.interval ? .on : .off; submenu.addItem(row)
  }
  let manual=NSMenuItem(title:"Solo al hacer clic",action:#selector(changeInterval(_:)),keyEquivalent:"")
  manual.target=self; manual.tag=0; manual.state=preferences.interval == 0 ? .on : .off; submenu.addItem(manual)
  intervals.submenu=submenu; menu.addItem(intervals)
  let pending=LoginItemManager.status == .requiresApproval
  let login=NSMenuItem(title:pending ? "Inicio de sesión: aprobar en Ajustes…" : "Iniciar al iniciar sesión",action:#selector(toggleLogin),keyEquivalent:"")
  login.target=self; login.state=LoginItemManager.status == .enabled ? .on : (pending ? .mixed : .off)
  if pending {
   let actions=NSMenu()
   let settings=NSMenuItem(title:"Abrir Ajustes del Sistema…",action:#selector(openLoginSettings),keyEquivalent:"")
   settings.target=self; actions.addItem(settings)
   let disable=NSMenuItem(title:"Desactivar inicio de sesión",action:#selector(toggleLogin),keyEquivalent:"")
   disable.target=self; actions.addItem(disable)
   login.submenu=actions
  }
  menu.addItem(login)
  menu.addItem(.separator())
  let quit=NSMenuItem(title:"Salir de ThermoBar",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q"); menu.addItem(quit)
 }
 @objc private func changeInterval(_ sender:NSMenuItem) { preferences.interval=sender.tag; monitor.start(interval:preferences.interval) }
 @objc private func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }
 @objc private func toggleLogin() {
  do { try LoginItemManager.toggle() }
  catch { let alert=NSAlert(); alert.messageText="No se pudo cambiar el inicio de sesión"; alert.informativeText=error.localizedDescription; alert.runModal() }
 }
 func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
  monitor.stop { sender.reply(toApplicationShouldTerminate: true) }
  return .terminateLater
 }
 func applicationWillTerminate(_ notification:Notification) {
  for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
  if let item { NSStatusBar.system.removeStatusItem(item) }
 }
}
MainActor.assumeIsolated {
 let app=NSApplication.shared
 let delegate=AppDelegate()
 app.delegate=delegate
 app.setActivationPolicy(.accessory)
 withExtendedLifetime(delegate) { app.run() }
}
