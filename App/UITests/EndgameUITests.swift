// Drives the real app: play a short game, open the review, try a puzzle.
import XCTest

final class EndgameUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  func testHomePlayReviewPuzzle() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-resetData"]
    app.launch()
    XCTAssertTrue(app.staticTexts["rating"].waitForExistence(timeout: 10))
    shot(app, "01-home")

    app.buttons["playBot"].tap()
    XCTAssertTrue(app.buttons["startGame"].waitForExistence(timeout: 5))
    shot(app, "02-play-setup")
    app.buttons["startGame"].tap()

    // play a few moves by tapping squares (white, from the start)
    let board = app.otherElements["board"].firstMatch
    XCTAssertTrue(board.waitForExistence(timeout: 5))
    for (from, to) in [("e2", "e4"), ("d2", "d4"), ("g1", "f3")] {
      XCTAssertTrue(app.staticTexts["yourMove"].waitForExistence(timeout: 15))
      sleep(1)
      tap(board, from); tap(board, to)
    }
    XCTAssertTrue(app.staticTexts["yourMove"].waitForExistence(timeout: 15))
    shot(app, "03-game")
    app.buttons["resign"].tap()
    // confirm in the dialog: the "Resign" button that isn't the toolbar one
    let confirm = app.buttons.matching(NSPredicate(format: "label == 'Resign' AND identifier != 'resign'")).firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 5))
    confirm.tap()
    XCTAssertTrue(app.buttons["reviewGame"].waitForExistence(timeout: 5))
    app.buttons["reviewGame"].tap()
    XCTAssertTrue(app.otherElements["reviewScreen"].waitForExistence(timeout: 60) || app.staticTexts["Review"].exists)
    sleep(1)
    // step to the first move: a classified move with a coach line shows up
    app.buttons["Next move"].tap()
    let classes = NSPredicate(format: "label MATCHES '(Best|Excellent|Good|Inaccuracy|Mistake|Blunder|Missed win).*'")
    XCTAssertTrue(app.staticTexts.matching(classes).firstMatch.waitForExistence(timeout: 5))
    shot(app, "04-review")

    app.tabBars.buttons["Puzzles"].tap()
    XCTAssertTrue(app.staticTexts["puzzleRating"].waitForExistence(timeout: 5))
    sleep(1)
    shot(app, "05-puzzles")
  }

  /// Tap a square on a white-oriented board.
  private func tap(_ board: XCUIElement, _ sq: String) {
    let f = Double(Array("abcdefgh").firstIndex(of: sq.first!)!)
    let r = Double(Int(String(sq.last!))!)
    board.coordinate(withNormalizedOffset: CGVector(dx: (f + 0.5) / 8, dy: (8 - r + 0.5) / 8)).tap()
  }

  private func shot(_ app: XCUIApplication, _ name: String) {
    let a = XCTAttachment(screenshot: app.screenshot())
    a.name = name
    a.lifetime = .keepAlways
    add(a)
  }

  /// App Store screenshots: a real miniature (Legal's mate) reviewed from Black's side.
  func testStoreScreenshots() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-resetData"]
    app.launch()

    app.tabBars.buttons["History"].tap()
    app.buttons["importPGN"].tap()
    let field = app.textViews["pgnField"]
    XCTAssertTrue(field.waitForExistence(timeout: 5))
    field.tap()
    field.typeText("1. e4 e5 2. Nf3 d6 3. Bc4 Bg4 4. Nc3 g6 5. Nxe5 Bxd1 6. Bxf7+ Ke7 7. Nd5# 1-0")
    app.buttons["Black"].tap()
    app.buttons["reviewPGN"].tap()
    let next = app.buttons["Next mistake"]
    XCTAssertTrue(next.waitForExistence(timeout: 90))
    // step to the big one: 5...Bxd1?? walks into Legal's mate
    for _ in 0..<3 where !app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'mate'")).firstMatch.exists {
      next.tap()
      sleep(1)
    }
    // tapping "Next mistake" makes XCUITest scroll it into view; scroll back to the top for the shot
    let scroll = app.scrollViews.firstMatch
    let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
    start.press(forDuration: 0.05, thenDragTo: scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
    sleep(1)
    shot(app, "store-2-review")

    app.tabBars.buttons["Puzzles"].tap()
    XCTAssertTrue(app.staticTexts["puzzleRating"].waitForExistence(timeout: 5))
    sleep(2)
    shot(app, "store-3-puzzles")

    app.tabBars.buttons["Play"].tap()
    XCTAssertTrue(app.buttons["startGame"].waitForExistence(timeout: 5))
    app.buttons["startGame"].tap()
    let board = app.otherElements["board"].firstMatch
    for (from, to) in [("e2", "e4"), ("g1", "f3"), ("f1", "c4")] {
      XCTAssertTrue(app.staticTexts["yourMove"].waitForExistence(timeout: 15))
      sleep(1)
      tap(board, from); tap(board, to)
    }
    XCTAssertTrue(app.staticTexts["yourMove"].waitForExistence(timeout: 15))
    app.buttons["hint"].tap()
    sleep(2)
    shot(app, "store-1-play")

    app.tabBars.buttons["Home"].tap()
    sleep(1)
    shot(app, "store-4-home")

    // a puzzle made from your own blunder
    app.buttons.matching(NSPredicate(format: "label CONTAINS 'Your blunders'")).firstMatch.tap()
    let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'You played'")).firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 5))
    row.tap()
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Find a better move'")).firstMatch.waitForExistence(timeout: 5))
    app.buttons["Show answer"].tap()
    sleep(1)
    shot(app, "store-5-blunder")
  }
}
