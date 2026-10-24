import SwiftUI
import DesignSystem

public struct GeneralSettingsSection: View {
    @Bindable var store: SettingsStore

    public init(store: SettingsStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("General Settings")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Toggle("Launch at Login", isOn: $store.launchAtLogin)
                .toggleStyle(.switch)

            Text("Automatically start DynamicNotch when you log into your Mac.")
                .font(.notchCaption)
                .foregroundStyle(.secondary)
        }
    }
}
