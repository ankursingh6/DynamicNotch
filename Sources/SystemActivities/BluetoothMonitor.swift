import Foundation
import IOBluetooth
import Diagnostics

public struct BTDevice: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let isConnected: Bool

    public init(id: String, name: String, isConnected: Bool) {
        self.id = id
        self.name = name
        self.isConnected = isConnected
    }
}

@MainActor
@Observable
public final class BluetoothMonitor {
    public var connectedDevices: [BTDevice] = []
    private let log = AppLogger(category: "BluetoothMonitor")

    public init() {}

    public func refresh() {
        guard let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            connectedDevices = []
            return
        }

        self.connectedDevices = paired
            .filter { $0.isConnected() }
            .map { device in
                BTDevice(
                    id: device.addressString ?? UUID().uuidString,
                    name: device.name ?? "Bluetooth Device",
                    isConnected: true
                )
            }
        log.debug("Found \(self.connectedDevices.count) connected Bluetooth devices")
    }
}
