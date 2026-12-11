// swift-tools-version: 6.0
// Stockfish 17 (GPL-3.0, see COPYING and AUTHORS) built in-process, small NNUE net only.
import PackageDescription

let package = Package(
  name: "Stockfish",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "StockfishCore", targets: ["StockfishCore"])],
  targets: [
    .target(
      name: "StockfishCore",
      exclude: ["sf/incbin/UNLICENCE"],
      cxxSettings: [
        .define("NNUE_EMBEDDING_OFF"),
        .define("SF_SMALLNET_ONLY"),
        .define("NDEBUG"),
        .unsafeFlags(["-O3"]),
      ]
    )
  ],
  cxxLanguageStandard: .cxx17
)
