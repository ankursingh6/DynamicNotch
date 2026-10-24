import Foundation
import Diagnostics

@MainActor
public final class ActivityCoordinator: ObservableObject {
    public static let shared = ActivityCoordinator()

    public let batteryMonitor = BatteryMonitor()
    public let bluetoothMonitor = BluetoothMonitor()
    private let log = AppLogger(category: "ActivityCoordinator")

    private init() {}

    public func startAll() {
        batteryMonitor.startMonitoring()
        bluetoothMonitor.refresh()
        log.info("Started all system activity monitors")
    }

    public func stopAll() {
        batteryMonitor.stopMonitoring()
        log.info("Stopped system activity monitors")
    }
}
