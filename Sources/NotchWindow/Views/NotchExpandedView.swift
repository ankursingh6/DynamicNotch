import SwiftUI
import Combine
import FeatureRegistry
import DesignSystem
import IOKit.ps

// MARK: – Expanded Notch View

/// The compact expanded workspace for DynamicNotch (460 × 160 pt).
/// Anchored flush against the MacBook top bezel.
///
/// Layout structure:
///  • Top Notch Bar (28 pt):
///      - Left ear (130 pt): Active feature title & icon
///      - Center gap (180 pt): Leaves physical MacBook camera cutout completely unobstructed
///      - Right ear (130 pt): Live clock, battery percentage pill, and collapse button
///  • Horizontal Feature Strip (24 pt):
///      - Pill buttons for all features (Media, Calendar, Notes, Tasks, Timer, Tray, Mirror)
///  • Active Feature Canvas (~100 pt):
///      - Sleek, compact, responsive content area
struct NotchExpandedView: View {

    @ObservedObject var stateMachine: NotchStateMachine
    @ObservedObject var registry: FeatureRegistry

    @State private var selectedID: FeatureID? = nil
    @State private var currentTime = ""
    @State private var batteryPct: Int = 100
    @State private var isCharging: Bool = false

    private var isMirrorActive: Bool {
        selectedID == .mirror || registry.activeFeatureID == .mirror
    }

    private let timer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    private var activeModule: AnyFeatureModule? {
        guard let id = selectedID else { return nil }
        return registry.module(for: id)
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Top Notch Bar (Wraps around physical camera notch) ───────
            HStack(spacing: 0) {
                // Left Ear
                HStack(spacing: 5) {
                    if let mod = activeModule {
                        Image(systemName: mod.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.notchAccent)
                        Text(mod.displayName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: isMirrorActive ? 220 : 130, alignment: .leading)

                // Center Notch Safety Gap (Matches 179pt physical camera cutout)
                Spacer(minLength: 0)
                    .frame(width: isMirrorActive ? 190 : 180)

                // Right Ear
                HStack(spacing: 6) {
                    Spacer(minLength: 0)

                    // Clock
                    Text(currentTime)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.65))

                    // Battery Pill
                    HStack(spacing: 2) {
                        Image(systemName: isCharging ? "bolt.fill" : (batteryPct <= 20 ? "battery.25" : "battery.100"))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(isCharging ? Color.green : (batteryPct <= 20 ? Color.red : Color.white.opacity(0.8)))
                        Text("\(batteryPct)%")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.08), in: Capsule())

                    // Close Button
                    Button {
                        withAnimation(.notchContract) {
                            _ = stateMachine.transition(to: .collapsed)
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .help("Collapse DynamicNotch")
                }
                .frame(width: isMirrorActive ? 220 : 130, alignment: .trailing)
            }
            .frame(height: 28)
            .padding(.horizontal, isMirrorActive ? 15 : 10)
            .padding(.top, 2)

            // ── Horizontal Feature Tabs ───────────────────────────────────
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(registry.allModules(), id: \.id) { module in
                        FeatureTabPill(
                            symbolName: module.symbolName,
                            label: module.displayName,
                            isSelected: selectedID == module.id
                        ) {
                            selectFeature(module.id)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
            }

            Divider()
                .background(Color.notchDivider)
                .padding(.horizontal, 10)

            // ── Feature Content Canvas ────────────────────────────────────
            Group {
                if let id = selectedID,
                   let view = registry.expandedView(for: id) {
                    view
                        .id(id)
                        .transition(.opacity)
                } else {
                    placeholderView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
        .onAppear {
            refreshSystemInfo()
            if let active = registry.activeFeatureID {
                selectedID = active
            } else if let first = registry.registeredIDs.first {
                selectFeature(first)
            }
        }
        .onReceive(timer) { _ in
            updateTimeOnly()
        }
        .onChange(of: registry.activeFeatureID) { _, newActive in
            if let newActive, selectedID != newActive {
                selectedID = newActive
            }
        }
    }

    private func selectFeature(_ id: FeatureID) {
        withAnimation(.notchSnap) {
            selectedID = id
            registry.setActiveFeatureIDSync(id)
        }
        Task { await registry.activate(id) }
    }

    private func updateTimeOnly() {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        currentTime = formatter.string(from: Date())
    }

    private func refreshSystemInfo() {
        updateTimeOnly()
        readBattery()
    }

    private func readBattery() {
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
            self.batteryPct = max > 0 ? Int((Double(current) / Double(max)) * 100) : 100
            let state = desc[kIOPSPowerSourceStateKey] as? String ?? ""
            self.isCharging = (state == kIOPSACPowerValue)
            break
        }
    }

    private var placeholderView: some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: "square.grid.2x2")
                .font(.system(size: IconSize.medium))
                .foregroundStyle(.white.opacity(0.3))
            Text("Select a feature")
                .font(.notchCaption)
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: – Feature Tab Pill

private struct FeatureTabPill: View {
    let symbolName: String
    let label: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbolName)
                    .font(.system(size: 10, weight: .medium))
                Text(label)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
            }
            .foregroundStyle(isSelected ? .white : Color.white.opacity(0.65))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                isSelected
                    ? Color.notchAccent.opacity(0.28)
                    : (isHovered ? Color.white.opacity(0.09) : Color.white.opacity(0.03)),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        isSelected ? Color.notchAccent.opacity(0.4) : Color.white.opacity(0.06),
                        lineWidth: 0.8
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
