import SwiftUI
import DesignSystem

public struct AppearanceSettingsSection: View {
    @Bindable var store: SettingsStore

    public init(store: SettingsStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Appearance")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Picker("Theme", selection: $store.appearanceMode) {
                ForEach(AppearanceMode.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Divider()

            Toggle("Enable Spring Animations", isOn: $store.animationsEnabled)
                .toggleStyle(.switch)

            if store.animationsEnabled {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Spring Response: \(String(format: "%.2f", store.springResponse))s")
                        .font(.notchBody)
                    Slider(value: $store.springResponse, in: 0.15...0.8, step: 0.01)

                    Text("Spring Damping: \(String(format: "%.2f", store.springDamping))")
                        .font(.notchBody)
                    Slider(value: $store.springDamping, in: 0.3...1.0, step: 0.01)
                }
                .padding(.top, Spacing.xs)
            }
        }
    }
}

public struct GestureSettingsSection: View {
    @Bindable var store: SettingsStore

    public init(store: SettingsStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Gestures & Interaction")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Toggle("Hover to Expand", isOn: $store.hoverToExpand)
                .toggleStyle(.switch)

            if store.hoverToExpand {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Hover Collapse Delay: \(String(format: "%.2f", store.hoverCollapseDelay))s")
                        .font(.notchBody)
                    Slider(value: $store.hoverCollapseDelay, in: 0.1...1.5, step: 0.05)
                }
            }

            Text("Swipe Down on Notch to Expand, Swipe Up to Collapse.")
                .font(.notchCaption)
                .foregroundStyle(.secondary)
        }
    }
}
