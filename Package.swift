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
            dependencies: ["AppCore"],
            path: "Sources/DynamicNotch",
            resources: [.process("Resources")]
        ),

        // ── Foundation modules ────────────────────────────────────────────────
        .target(name: "Diagnostics",     path: "Sources/Diagnostics"),
        .target(name: "Notifications",   path: "Sources/Notifications",
                dependencies: ["Diagnostics"]),
        .target(name: "Persistence",     path: "Sources/Persistence",
                dependencies: ["Diagnostics"]),

        // ── Feature protocol layer ─────────────────────────────────────────────
        .target(name: "FeatureRegistry", path: "Sources/FeatureRegistry",
                dependencies: ["Diagnostics"]),

        // ── Notch window ──────────────────────────────────────────────────────
        .target(name: "NotchWindow",     path: "Sources/NotchWindow",
                dependencies: ["FeatureRegistry", "Diagnostics"]),

        // ── Feature modules ───────────────────────────────────────────────────
        .target(name: "MediaFeature",
                dependencies: ["FeatureRegistry", "Diagnostics", "Notifications"],
                path: "Sources/MediaFeature"),
        .target(name: "CalendarFeature",
                dependencies: ["FeatureRegistry", "Persistence", "Diagnostics", "Notifications"],
                path: "Sources/CalendarFeature"),
        .target(name: "NotesFeature",
                dependencies: ["FeatureRegistry", "Persistence", "Diagnostics"],
                path: "Sources/NotesFeature"),
        .target(name: "TasksFeature",
                dependencies: ["FeatureRegistry", "Persistence", "Diagnostics", "Notifications"],
                path: "Sources/TasksFeature"),
        .target(name: "TimerFeature",
                dependencies: ["FeatureRegistry", "Persistence", "Diagnostics", "Notifications"],
                path: "Sources/TimerFeature"),
        .target(name: "TrayFeature",
                dependencies: ["FeatureRegistry", "Persistence", "Diagnostics"],
                path: "Sources/TrayFeature"),
        .target(name: "MirrorFeature",
                dependencies: ["FeatureRegistry", "Diagnostics"],
                path: "Sources/MirrorFeature"),
        .target(name: "SystemActivities",
                dependencies: ["FeatureRegistry", "Diagnostics", "Notifications"],
                path: "Sources/SystemActivities"),

        // ── Settings ──────────────────────────────────────────────────────────
        .target(name: "Settings",
                dependencies: ["FeatureRegistry", "Persistence", "Diagnostics"],
                path: "Sources/Settings"),

        // ── App coordinator (wires everything together) ───────────────────────
        .target(
            name: "AppCore",
            dependencies: [
                "NotchWindow", "FeatureRegistry", "Persistence",
                "Diagnostics", "Notifications",
                "MediaFeature", "CalendarFeature", "NotesFeature",
                "TasksFeature", "TimerFeature", "TrayFeature",
                "MirrorFeature", "SystemActivities", "Settings",
            ],
            path: "Sources/AppCore"
        ),

        // ── Tests ─────────────────────────────────────────────────────────────
        .testTarget(name: "NotchWindowTests",
                    dependencies: ["NotchWindow"],
                    path: "Tests/NotchWindowTests"),
        .testTarget(name: "TimerFeatureTests",
                    dependencies: ["TimerFeature", "Persistence"],
                    path: "Tests/TimerFeatureTests"),
        .testTarget(name: "PersistenceTests",
                    dependencies: ["Persistence"],
                    path: "Tests/PersistenceTests"),
        .testTarget(name: "NotesFeatureTests",
                    dependencies: ["NotesFeature", "Persistence"],
                    path: "Tests/NotesFeatureTests"),
        .testTarget(name: "TasksFeatureTests",
                    dependencies: ["TasksFeature", "Persistence"],
                    path: "Tests/TasksFeatureTests"),
        .testTarget(name: "CalendarFeatureTests",
                    dependencies: ["CalendarFeature"],
                    path: "Tests/CalendarFeatureTests"),
    ],
    swiftLanguageModes: [.v6]
)
