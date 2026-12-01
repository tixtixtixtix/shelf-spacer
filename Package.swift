// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ShelfSpacer",
    platforms: [.macOS(.v14)],
    products: [
        // A droplet is a loadable bundle, so its product is a dynamic library.
        // Do not make it static: the app already carries DroppyKit, and a
        // second copy inside the droplet gives the same type two metadata
        // records, which fails every cast between them.
        .library(name: "ShelfSpacer", type: .dynamic, targets: ["ShelfSpacer"])
    ],
    dependencies: [
        // The same version as kit.minAPI in droplet.json: the oldest DroppyKit
        // the droplet uses. `droppykit update --raise` moves both.
        .package(url: "https://gitlab.com/droppyformac1/droppykit.git", from: "1.30.0")
    ],
    targets: [
        .target(
            name: "ShelfSpacer",
            dependencies: [.product(name: "DroppyKit", package: "droppykit")],
            // Your own words. `droppykit build` compiles the catalog into the
            // bundle, where String(dropletLocalized:) and DropletText read
            // it; SwiftPM must not treat it as a resource of its own.
            exclude: ["Localizable.xcstrings"]
        ),
        .executableTarget(
            name: "ShelfSpacerHarness",
            dependencies: [
                "ShelfSpacer",
                .product(name: "DroppyKitHarness", package: "droppykit")
            ]
        )
    ]
)
