// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DynamicNotch",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "DynamicNotch", targets: ["DynamicNotch"]),
    ],
    targets: [

        // ── Executable ────────────────────────────────────────────────────────
        .executableTarget(
            name: "DynamicNotch",
            dependencies: ["AppCore", "Settings"],
            path: "Sources/DynamicNotch",
            exclude: ["Info.plist", "Resources"]
        ),

        // ── Foundation modules ────────────────────────────────────────────────
        .target(
            name: "Diagnostics",
            path: "Sources/Diagnostics"
        ),
        .target(
            name: "DesignSystem",
            path: "Sources/DesignSystem"
        ),
        .target(
            name: "Notifications",
            dependencies: ["Diagnostics"],
            path: "Sources/Notifications"
        ),
        .target(
            name: "Persistence",
            dependencies: ["Diagnostics"],
            path: "Sources/Persistence"
        ),

        // ── Feature protocol layer ─────────────────────────────────────────────
        .target(
            name: "FeatureRegistry",
            dependencies: ["Diagnostics"],
            path: "Sources/FeatureRegistry"
        ),

        // ── Notch window ──────────────────────────────────────────────────────
        .target(
            name: "NotchWindow",
            dependencies: ["FeatureRegistry", "DesignSystem", "Diagnostics", "TimerFeature", "MediaFeature"],
            path: "Sources/NotchWindow"
        ),

        // ── Feature modules ───────────────────────────────────────────────────
        .target(
            name: "MediaFeature",
            dependencies: ["FeatureRegistry", "DesignSystem", "Diagnostics", "Notifications"],
            path: "Sources/MediaFeature"
        ),
        .target(
            name: "CalendarFeature",
            dependencies: ["FeatureRegistry", "DesignSystem", "Persistence", "Diagnostics", "Notifications"],
            path: "Sources/CalendarFeature"
        ),
        .target(
            name: "NotesFeature",
            dependencies: ["FeatureRegistry", "DesignSystem", "Persistence", "Diagnostics"],
            path: "Sources/NotesFeature"
        ),
        .target(
            name: "TasksFeature",
            dependencies: ["FeatureRegistry", "DesignSystem", "Persistence", "Diagnostics", "Notifications"],
            path: "Sources/TasksFeature"
        ),
        .target(
            name: "TimerFeature",
            dependencies: ["FeatureRegistry", "DesignSystem", "Persistence", "Diagnostics", "Notifications"],
            path: "Sources/TimerFeature"
        ),
        .target(
            name: "TrayFeature",
            dependencies: ["FeatureRegistry", "DesignSystem", "Persistence", "Diagnostics"],
            path: "Sources/TrayFeature"
        ),
        .target(
            name: "MirrorFeature",
            dependencies: ["FeatureRegistry", "DesignSystem", "Diagnostics"],
            path: "Sources/MirrorFeature"
        ),
        .target(
            name: "SystemActivities",
            dependencies: ["FeatureRegistry", "Diagnostics", "Notifications"],
            path: "Sources/SystemActivities"
        ),

        // ── Settings ──────────────────────────────────────────────────────────
        .target(
            name: "Settings",
            dependencies: ["FeatureRegistry", "DesignSystem", "Persistence", "Diagnostics"],
            path: "Sources/Settings"
        ),

        // ── App coordinator (wires everything together) ───────────────────────
        .target(
            name: "AppCore",
            dependencies: [
                "NotchWindow", "FeatureRegistry", "Persistence",
                "Diagnostics", "Notifications", "DesignSystem",
                "MediaFeature", "CalendarFeature", "NotesFeature",
                "TasksFeature", "TimerFeature", "TrayFeature",
                "MirrorFeature", "SystemActivities", "Settings",
            ],
            path: "Sources/AppCore"
        ),

        // ── Tests ─────────────────────────────────────────────────────────────
        .testTarget(
            name: "NotchWindowTests",
            dependencies: ["NotchWindow"],
            path: "Tests/NotchWindowTests"
        ),
        .testTarget(
            name: "TimerFeatureTests",
            dependencies: ["TimerFeature", "Persistence"],
            path: "Tests/TimerFeatureTests"
        ),
        .testTarget(
            name: "PersistenceTests",
            dependencies: ["Persistence"],
            path: "Tests/PersistenceTests"
        ),
        .testTarget(
            name: "NotesFeatureTests",
            dependencies: ["NotesFeature", "Persistence"],
            path: "Tests/NotesFeatureTests"
        ),
        .testTarget(
            name: "TasksFeatureTests",
            dependencies: ["TasksFeature", "Persistence"],
            path: "Tests/TasksFeatureTests"
        ),
        .testTarget(
            name: "CalendarFeatureTests",
            dependencies: ["CalendarFeature"],
            path: "Tests/CalendarFeatureTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
