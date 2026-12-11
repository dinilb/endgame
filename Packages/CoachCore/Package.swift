// swift-tools-version: 6.0
// Everything that isn't UI: rules, engine, review maths, coach lines, bot, puzzles, storage.
// Builds and tests on macOS too, so `swift test` needs no simulator.
import PackageDescription

let package = Package(
  name: "CoachCore",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "CoachCore", targets: ["CoachCore"])],
  dependencies: [
    .package(path: "../Stockfish"),
    .package(url: "https://github.com/chesskit-app/chesskit-swift", exact: "0.17.0"),
  ],
  targets: [
    .target(
      name: "CoachCore",
      dependencies: [
        .product(name: "StockfishCore", package: "Stockfish"),
        .product(name: "ChessKit", package: "chesskit-swift"),
      ]
    ),
    .executableTarget(name: "spike", dependencies: ["CoachCore"]),
    .testTarget(name: "CoachCoreTests", dependencies: ["CoachCore"]),
  ]
)
