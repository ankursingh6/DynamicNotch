import Foundation
import IOKit.ps
import Diagnostics
import Notifications

@MainActor
@Observable
public final class BatteryMonitor {
    public var percentage: Int = 100
    public var isCharging: Bool = false
    public var isLow: Bool { percentage <= 20 && !isCharging }

    private var monitorTask: Task<Void, Never>? = nil
    private var lastLowAlertTime: Date? = nil
    private let log = AppLogger(category: "BatteryMonitor")

    public init() {}

    public func startMonitoring() {
        monitorTask?.cancel()
        refresh()

        monitorTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard let self, !Task.isCancelled else { break }
                self.refresh()
            }
        }
        log.info("Battery monitoring started")
    }

    public func stopMonitoring() {
        monitorTask?.cancel()
        monitorTask = nil
        log.info("Battery monitoring stopped")
    }

    public func refresh() {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return
        }

        for source in sources {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }

            let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 100
            let max = desc[kIOPSMaxCapacityKey] as? Int ?? 100
            self.percentage = max > 0 ? Int((Double(current) / Double(max)) * 100) : 100

            let state = desc[kIOPSPowerSourceStateKey] as? String ?? ""
            self.isCharging = (state == kIOPSACPowerValue)
            break
        }

        if isLow {
            let now = Date()
            if lastLowAlertTime == nil || now.timeIntervalSince(lastLowAlertTime!) > 3600 {
                lastLowAlertTime = now
                Task {
                    await NotificationManager.shared.schedule(
                        id: "battery.low",
                        title: "Low Battery",
                        body: "Your Mac battery is at \(self.percentage)%. Connect your power adapter.",
                        after: 0.1
                    )
                }
            }
        }
        log.debug("Battery status: \(self.percentage)% (charging: \(self.isCharging))")
    }
}
