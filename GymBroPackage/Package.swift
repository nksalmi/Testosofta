// swift-tools-version: 6.2

import PackageDescription

let package = Package(
  name: "GymBroPackage",
  defaultLocalization: "en",
  platforms: [
    .iOS("27.0")
  ],
  products: [
    // App
    .library(name: "AppFeature", targets: ["AppFeature"]),

    // Core
    .library(name: "Database", targets: ["Database"]),
    .library(name: "DesignSystem", targets: ["DesignSystem"]),
    .library(name: "GymAssets", targets: ["GymAssets"]),
    .library(name: "L10n", targets: ["L10n"]),
    .library(name: "Routing", targets: ["Routing"]),

    // Features
    .library(name: "AboutFeature", targets: ["AboutFeature"]),
    .library(name: "AIPlanFeature", targets: ["AIPlanFeature"]),
    .library(name: "AwardsFeature", targets: ["AwardsFeature"]),
    .library(name: "CompareFeature", targets: ["CompareFeature"]),
    .library(name: "ExercisesFeature", targets: ["ExercisesFeature"]),
    .library(name: "HomeFeature", targets: ["HomeFeature"]),
    .library(name: "MeasuresFeature", targets: ["MeasuresFeature"]),
    .library(name: "MomentsFeature", targets: ["MomentsFeature"]),
    .library(name: "NotesFeature", targets: ["NotesFeature"]),
    .library(name: "NutritionFeature", targets: ["NutritionFeature"]),
    .library(name: "OnboardingFeature", targets: ["OnboardingFeature"]),
    .library(name: "PlacesFeature", targets: ["PlacesFeature"]),
    .library(name: "ProfileFeature", targets: ["ProfileFeature"]),
    .library(name: "ProgressFeature", targets: ["ProgressFeature"]),
    .library(name: "RoutinesFeature", targets: ["RoutinesFeature"]),
    .library(name: "SessionFeature", targets: ["SessionFeature"]),
    .library(name: "SettingsFeature", targets: ["SettingsFeature"]),
    .library(name: "ShareFeature", targets: ["ShareFeature"]),
    .library(name: "StickerFeature", targets: ["StickerFeature"]),
    .library(name: "TimelineFeature", targets: ["TimelineFeature"]),
    .library(name: "ToolsFeature", targets: ["ToolsFeature"]),
    .library(name: "TrainFeature", targets: ["TrainFeature"]),
  ],
  dependencies: [
    .package(url: "https://github.com/phosphor-icons/swift", from: "2.0.0"),
    .package(url: "https://github.com/pointfreeco/sqlite-data", from: "1.0.0"),
    .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.20.0"),
    .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.9.0"),
    .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.18.0"),
  ],
  targets: [
    // MARK: - App

    .target(
      name: "AppFeature",
      dependencies: [
        "AboutFeature",
        "AIPlanFeature",
        "AwardsFeature",
        "CompareFeature",
        "Database",
        "DesignSystem",
        "ExercisesFeature",
        "HomeFeature",
        "L10n",
        "MeasuresFeature",
        "MomentsFeature",
        "NotesFeature",
        "NutritionFeature",
        "OnboardingFeature",
        "PlacesFeature",
        "ProfileFeature",
        "ProgressFeature",
        "RoutinesFeature",
        "Routing",
        "SessionFeature",
        "SettingsFeature",
        "ShareFeature",
        "StickerFeature",
        "TimelineFeature",
        "ToolsFeature",
        "TrainFeature",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),

    // MARK: - Core

    .target(
      name: "Database",
      dependencies: [
        "GymAssets",
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "DesignSystem",
      dependencies: [
        "GymAssets",
        .product(name: "PhosphorSwift", package: "swift"),
      ]
    ),
    .target(
      name: "GymAssets",
      resources: [
        .copy("Resources/Art"),
        .copy("Resources/Badges"),
        .process("Resources/Audio"),
        .process("Resources/Data"),
        .process("Resources/Fonts"),
        .process("Resources/Images.xcassets"),
      ]
    ),
    .target(
      name: "L10n",
      resources: [
        .process("Resources")
      ]
    ),
    .target(
      name: "Routing"
    ),

    // MARK: - Features

    .target(
      name: "AboutFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "AIPlanFeature",
      dependencies: [
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
    .target(
      name: "AwardsFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "CompareFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "ExercisesFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "HomeFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "MeasuresFeature",
      dependencies: [
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
    .target(
      name: "MomentsFeature",
      dependencies: [
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
    .target(
      name: "NotesFeature",
      dependencies: [
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
    .target(
      name: "NutritionFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "OnboardingFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "PlacesFeature",
      dependencies: [
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
    .target(
      name: "ProfileFeature",
      dependencies: [
        "AwardsFeature",
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "ProgressFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "RoutinesFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "SessionFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "SettingsFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "ShareFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "StickerFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),
    .target(
      name: "TimelineFeature",
      dependencies: [
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
    .target(
      name: "ToolsFeature",
      dependencies: [
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
    .target(
      name: "TrainFeature",
      dependencies: [
        "Database",
        "DesignSystem",
        "L10n",
        "Routing",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
        .product(name: "SQLiteData", package: "sqlite-data"),
      ]
    ),

    // MARK: - Tests

    .testTarget(
      name: "AwardsFeatureTests",
      dependencies: [
        "AwardsFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: [
        "__Snapshots__"
      ]
    ),
    .testTarget(
      name: "CompareFeatureTests",
      dependencies: [
        "CompareFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
      ]
    ),
    .testTarget(
      name: "DatabaseTests",
      dependencies: [
        "Database",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
      ]
    ),
    .testTarget(
      name: "ExercisesFeatureTests",
      dependencies: [
        "ExercisesFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: [
        "__Snapshots__",
      ]
    ),
    .testTarget(
      name: "HomeFeatureTests",
      dependencies: [
        "HomeFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: [
        "__Snapshots__"
      ]
    ),
    .testTarget(
      name: "OnboardingFeatureTests",
      dependencies: [
        "OnboardingFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
      ]
    ),
    .testTarget(
      name: "ProfileFeatureTests",
      dependencies: [
        "ProfileFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: [
        "__Snapshots__"
      ]
    ),
    .testTarget(
      name: "ProgressFeatureTests",
      dependencies: [
        "ProgressFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: [
        "__Snapshots__"
      ]
    ),
    .testTarget(
      name: "RoutinesFeatureTests",
      dependencies: [
        "RoutinesFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: [
        "__Snapshots__"
      ]
    ),
    .testTarget(
      name: "ShareFeatureTests",
      dependencies: [
        "ShareFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
      ]
    ),
    .testTarget(
      name: "StickerFeatureTests",
      dependencies: [
        "StickerFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
      ]
    ),
    .testTarget(
      name: "SessionFeatureTests",
      dependencies: [
        "ProgressFeature",
        "SessionFeature",
        "TrainFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: [
        "__Snapshots__"
      ]
    ),
    .testTarget(
      name: "SettingsFeatureTests",
      dependencies: [
        "SettingsFeature",
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
      ]
    ),
    .testTarget(
      name: "AppFeatureTests",
      dependencies: [
        "AppFeature",
        "TrainFeature",
        .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
      ]
    ),
  ]
)

// SwiftLint runs on every build of every target, so warnings show up inline in Xcode.
// Skipped on CI (Xcode Cloud and GitHub Actions set `CI`): build plugins need a manual
// "Trust & Enable" there, and GitHub Actions already runs SwiftLint as its own job.
if Context.environment["CI"] == nil {
  package.dependencies.append(
    .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", from: "0.65.0")
  )
  for target in package.targets where target.type == .regular || target.type == .test {
    target.plugins =
      (target.plugins ?? []) + [
        .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins")
      ]
  }
}
