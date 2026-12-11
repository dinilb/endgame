# Development notes

## Layout

- `project.yml`: XcodeGen spec. The app's display name lives here (`APP_DISPLAY_NAME`). `xcodegen generate` makes `Endgame.xcodeproj` (not committed).
- `App/Sources/`: SwiftUI app (models and screens). `App/Resources/`: Stockfish small net (`nn-37f18f62d772.nnue`) and `puzzles.sqlite`.
- `design/`: design spec (`DESIGN.md`), theme tokens (`Theme.swift`), shared views, icon source, piece set.
- `Packages/Stockfish/`: Stockfish 17 source (GPLv3) with an in-process UCI bridge (`sf_bridge.cpp`). Patched with `SF_SMALLNET_ONLY` so only the small net ships, and `arch.h` picks NEON on arm64.
- `Packages/CoachCore/`: everything that isn't UI: rules (ChessKit), engine actor, review maths, move classifier, coach lines, bot, PGN, puzzles (SQLite), saved data. Builds and tests on macOS.
- `scripts/build-puzzles.py`: makes `puzzles.sqlite` from the lichess puzzle dump.
- `site/`: privacy and support pages.

## Commands

- Core tests: `cd Packages/CoachCore && swift test`
- Engine speed check: `cd Packages/CoachCore && swift run -c release spike ../../App/Resources/nn-37f18f62d772.nnue`
- App build: `xcodegen generate && xcodebuild -project Endgame.xcodeproj -scheme Endgame -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath build/DD build`
- UI test and screenshots on a simulator: `scripts/verify-app.sh`
- Release archive (no upload): `scripts/release-archive.sh`, with your own App Store Connect API key in `ASC_KEY_ID`, `ASC_KEY_PATH` and `ASC_ISSUER_ID`.
