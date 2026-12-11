# Endgame

A free, offline chess coach for iPhone. Play a bot from 400 to 2500, get every game reviewed move by move by Stockfish, and train on about 100,000 rated puzzles plus puzzles made from your own blunders. No ads, no accounts, no network.

This is the source of the App Store app, published to meet the GPL (the app ships Stockfish).

## What's in it

- Engine: Stockfish 17, built into the app as a Swift package (small NNUE net only, so the app stays small).
- Review: lichess win % and accuracy formulas; every move classed best, excellent, good, inaccuracy, mistake, blunder or missed win, with a plain-English coach line.
- Puzzles: a rated subset of the lichess puzzle database, filterable by theme.

## Build

Needs Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
xcodebuild -project Endgame.xcodeproj -scheme Endgame -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/DD build
```

Core logic tests (macOS, no simulator): `cd Packages/CoachCore && swift test`.

To run on a device, set your own `DEVELOPMENT_TEAM` in `project.yml`. More in `CONTRIBUTING.md`.

## Credits

- [Stockfish](https://stockfishchess.org) by the Stockfish developers, GPLv3 (`Packages/Stockfish/COPYING`, `AUTHORS`).
- [lichess.org puzzle database](https://database.lichess.org), CC0. Thanks to lichess and its players.
- cburnett pieces by Colin M.L. Burnett, GPLv2 or later.
- [ChessKit](https://github.com/chesskit-app/chesskit-swift) by chesskit-app, MIT.
- Accuracy and win % formulas from lichess (lila).

## Licence

GPLv3, see `LICENSE`.

Support: a@dinilb.com
