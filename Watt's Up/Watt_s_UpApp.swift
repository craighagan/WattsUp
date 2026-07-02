//
//  Watt_s_UpApp.swift
//  Watt's Up
//
//  Created by Luigi Cruz on 3/28/23.
//

import SwiftUI
import IOKit.ps

class PowerMonitor: ObservableObject {
    @Published var chargingSpeed: Int = 0
    @Published var chargingSpeedLabel: String = "Laptop not charging."
    @Published var chargingUnit: String = "W"
    @Published var chargingState: Bool = false

    private var runLoopSource: CFRunLoopSource?

    init() {
        startMonitoring()
        updatePowerState()
    }

    private func startMonitoring() {
        let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        runLoopSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context = context else { return }
            let monitor = Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue()
            DispatchQueue.main.async {
                monitor.updatePowerState()
            }
        }, context).takeRetainedValue()

        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .defaultMode)
    }

    func updatePowerState() {
        guard isCharging() else {
            chargingSpeed = 0
            chargingSpeedLabel = "Laptop not charging."
            chargingState = false
            updateDockIcon(nil)
            return
        }

        chargingSpeed = getACChargerWatts()
        chargingSpeedLabel = "Current negotiated charging speed is"
        chargingState = true
        updateDockIcon(chargingSpeed)
    }

    private func updateDockIcon(_ watts: Int?) {
        guard let watts = watts, watts > 0 else {
            NSApp.applicationIconImage = nil
            return
        }

        guard let appIcon = NSImage(named: "AppIcon") ?? NSApp.applicationIconImage else {
            NSApp.applicationIconImage = nil
            return
        }

        let size = NSSize(width: 128, height: 128)
        let image = NSImage(size: size, flipped: false) { rect in
            appIcon.draw(in: rect)

            let text = "\(watts)W"
            let fontSize: CGFloat = watts >= 100 ? 42 : 50
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.boldSystemFont(ofSize: fontSize),
                .foregroundColor: NSColor.white,
                .strokeColor: NSColor.black,
                .strokeWidth: -4.0,
            ]
            let attrString = NSAttributedString(string: text, attributes: attrs)
            let textSize = attrString.size()
            let textRect = NSRect(
                x: (rect.width - textSize.width) / 2,
                y: (rect.height - textSize.height) / 2,
                width: textSize.width,
                height: textSize.height
            )
            attrString.draw(in: textRect)
            return true
        }

        NSApp.applicationIconImage = image
    }

    private func getACChargerWatts() -> Int {
        guard let details = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any],
              let watts = details[kIOPSPowerAdapterWattsKey] as? Int else {
            return 0
        }
        return watts
    }

    private func isCharging() -> Bool {
        guard let powerSource = IOPSGetProvidingPowerSourceType(nil)?.takeRetainedValue() as String? else {
            return false
        }
        return powerSource == kIOPMACPowerKey || powerSource == kIOPMUPSPowerKey
    }

    deinit {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows {
                window.makeKeyAndOrderFront(self)
            }
        }
        return true
    }
}

@main
struct Watt_s_UpApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var powerMonitor = PowerMonitor()

    var body: some Scene {
        WindowGroup {
            ContentView(
                chargingSpeed: $powerMonitor.chargingSpeed,
                chargingSpeedLabel: $powerMonitor.chargingSpeedLabel,
                chargingUnit: $powerMonitor.chargingUnit,
                chargingState: $powerMonitor.chargingState
            )
            .frame(width: 400, height: 300)
            .fixedSize()
        }
        .windowResizability(.contentSize)
    }
}
