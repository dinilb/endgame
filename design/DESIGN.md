# Endgame: design

## Direction

A calm study room, not an arcade. Soft stone-grey ground, a cool slate board, near-black ink, and one violet accent that always means "the best thing to do" (the best move, the primary button, your rating). Native iPhone throughout: system fonts, SF Symbols, real tab bar, sheets, haptics. Richness goes in two places only: the eval graph in review and your rating set huge in violet on home. Everything else stays quiet.

Who and where: a club player on the couch at night, phone in one hand, going over the game they just lost. Light by default (soft light greys), with a proper dark mode that's a tinted graphite, never black + glow.

Original on purpose: no green, no brown wood board, no mascot, no "brilliant" teal. Classifications are plain words with chess glyphs (`!`, `?!`, `?`, `??`), not cartoon icons.

Why violet: it's unused by the big chess apps, and it's held to one meaning.

## Colour tokens

All defined in `Theme.swift` as adaptive colours (light / dark).

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `ground` | `#E6E5E1` | `#141416` | screen background |
| `surface` | `#F2F1ED` | `#1E1E21` | cards, sheets |
| `surfaceSunk` | `#DCDBD6` | `#0E0E10` | wells, segmented track, graph bg |
| `hairline` | `#CFCDC7` | `#2C2C30` | 1 px separators only |
| `ink` | `#1B1A19` | `#EDECE8` | primary text |
| `inkSoft` | `#5E5C58` | `#A3A19C` | secondary text (AA on ground) |
| `inkFaint` | `#8F8C86` | `#6C6A66` | tertiary, move numbers |
| `accent` | `#5847D6` | `#8D80F2` | primary action, best move, rating |
| `accentSoft` | `#5847D6` @ 12% | `#8D80F2` @ 18% | selected states, coach bubble |
| `onAccent` | `#FFFFFF` | `#14121F` | text on accent |
| `win` | `#2F7D62` | `#5DBE97` | win result, solved puzzle |
| `loss` | `#C2413A` | `#F07A70` | loss result, failed puzzle |

Rules: border or shadow, never both. Cards have neither on light (the tone step from ground is enough); dark cards get a `hairline` stroke. No gradients except the eval graph fill.

## Board

| Token | Light & dark | Note |
| --- | --- | --- |
| `squareLight` | `#E3E4DF` | chalk |
| `squareDark` | `#7F8F96` | slate |
| `lastMove` | `#5847D6` @ 22% over square | violet wash on from/to |
| `selected` | `#5847D6` @ 38% | tapped piece square |
| `legalDot` | `#1B1A19` @ 22%, 30% of square | empty target |
| `legalRing` | `#1B1A19` @ 22%, 8% stroke inset | capture target |
| `check` | `#C2413A` radial @ 55% | king in check |
| `arrowBest` | `#5847D6` @ 85% | engine best move |
| `arrowPlayed` | `#1B1A19` @ 35% | what you played (review) |
| `arrowUser` | `#D9792B` @ 80% | long-press drawn arrows |
| coordinates | 10 pt semibold, opposite square colour @ 80% | inside corners |

Board stays the same in dark mode (it's a physical object). Pieces: a free, licence-clean set (cburnett is CC BY-SA, credit in About; or Merida/"alpha" equivalents). Arrows: 0.18 × square width shaft, rounded caps, triangle head 0.45 × square.

## Move classifications

Circle badge, 18 pt (inline in move list) / 28 pt (on board corner of the destination square). Glyph is text in SF Pro Rounded Heavy, or an SF Symbol where noted.

| Class | Colour light / dark | Badge content | Coach word |
| --- | --- | --- | --- |
| best | `#5847D6` / `#8D80F2` | `star.fill` | Best |
| excellent | `#3B78C9` / `#6EA4EC` | `!` | Excellent |
| good | `#6F8A82` / `#93AFA6` | `checkmark` | Good |
| inaccuracy | `#D98A2B` / `#EBA552` | `?!` | Inaccuracy |
| mistake | `#DB6235` / `#F08456` | `?` | Mistake |
| blunder | `#C2413A` / `#F07A70` | `??` | Blunder |
| missed win | `#A8457A` / `#E07FB0` | `arrow.uturn.down` | Missed win |

`MoveClass` itself lives in CoachCore; `Theme.swift` only extends it with `color`, `symbol`, `badgeGlyph`.

Never rely on colour alone: the glyph and the word always come with it.

## Type

System only (SF Pro, SF Pro Rounded for numbers), all Dynamic Type relative.

| Token | Spec | Use |
| --- | --- | --- |
| `display` | 34 bold rounded | screen titles via large nav title |
| `hero` | 96 heavy rounded, tracking -3, `accent` | your rating on home, nothing else |
| `numberXL` | 44 bold rounded, monospaced digits | accuracy %, rating |
| `title` | 22 semibold | card titles |
| `headline` | 17 semibold | rows, buttons |
| `body` | 17 regular | coach lines, text |
| `callout` | 15 regular | secondary lines |
| `caption` | 13 medium | labels, sentence case, never tracked caps |
| `moveText` | 15 medium, monospaced digits | SAN move list |

## Spacing, radii, motion

- Spacing scale (pt): 4, 8, 12, 16, 20, 24, 32, 48. Screen side margin 20. Gap inside a group 8, between groups 24.
- Radii: board 10, card 22, button 16 (continuous corners), chip/badge full capsule, sheet system.
- Tap targets 44 pt minimum. Primary button 56 tall.
- Motion: piece moves 0.18 s ease-out; arrows fade 0.15 s; eval bar 0.35 s spring (response 0.35, damping 0.9); sheets system. No bounce, no looping animation, respect Reduce Motion (pieces snap, bar jumps).
- Haptics: `.selection` on piece pick-up and segmented change; `.impact(.light)` on move drop; `.impact(.rigid)` on capture; `.success` puzzle solved; `.error` wrong puzzle move; `.warning` when review lands on a blunder. Nothing else buzzes.

## Components

- **PrimaryButton**: full width, 56 tall, `accent` fill, `onAccent` headline, radius 16. Pressed = scale 0.98 + 90% opacity. One per screen.
- **SecondaryButton**: same shape, `surfaceSunk` fill, `ink` label.
- **Card**: `surface`, radius 22, padding 16, no shadow (dark: hairline).
- **Segmented control**: `surfaceSunk` capsule track, selected pill in `surface` with `ink` text; used for colour (white / random / black) and time control. Native `Picker(.segmented)` is fine elsewhere.
- **EvalBar**: vertical 10 pt wide beside the board (board left edge), full board height, radius 5. White share = `#F4F3EF`, black share = `#2A2A2D`, with a 1 px hairline split. Score label (e.g. `+1.4`, `M3`) 11 pt bold rounded at the leading side's end. Animate fill.
- **EvalGraph**: full-width card 120 tall. Area above zero filled `#F4F3EF`, below filled `#55555B` on light / `#2A2A2D` on dark (softer than the bar) (white/black advantage, same as bar), clamped ±6. Zero line hairline. Dots on the line for inaccuracy/mistake/blunder in their colours (5 pt). Scrubbable: drag moves the board, current ply = a 1 px `accent` vertical line. This is the signature moment.
- **CoachLine**: bubble in `accentSoft`, radius 18, leading ClassificationBadge (28) + headline word ("Mistake") + body sentence in plain English ("This drops your knight. Nf3 kept it defended."). Best line underneath in `moveText` with a small "show" button that draws the arrow.
- **ClassificationBadge**: see table.
- **MoveList**: horizontal scrolling chips in game view (`moveText`, current move chip in `accentSoft`), grid of numbered pairs in review with inline badges.
- **PuzzleResult**: bottom card slides up: solved = `win` checkmark circle + "Solved" + rating delta (+8) in rounded bold + Next button; failed = `loss` xmark + "Not quite" + the solution button + Retry/Next.
- **StatRow**: label left `inkSoft` caption, value right rounded semibold. Used sparingly, not as filler tiles.

## Screens

Tab bar (system `TabView`, 4 tabs): Home `house`, Play `checkerboard.rectangle`, Puzzles `puzzlepiece`, History `clock`. Tint `accent`. About lives behind a gear in Home's toolbar.

1. **Home**: large title "Today", gear for About. Rating at `hero` size in `accent` + caption "Your rating, up 104 this month" + a tiny 30-day line (accent, 2 pt, no fill). Then one PrimaryButton "Play a bot". Then two cards side by side: "Daily puzzles" (rating + streak count) and "Your blunders" (count to fix). Then "Last game" card: opponent, result word, accuracy %, "Review" button. Empty state on first launch: "Play your first game to get a rating."
2. **Play setup** (sheet from Home or Play tab): bot strength slider with level name and approx Elo (e.g. "Level 6, about 1400"), colour segmented (White / Random / Black), time segmented (No clock / 10 min / 5+3), toggle "Hints allowed (unrated)". PrimaryButton "Start game".
3. **Game**: top bar: opponent name + level, clock if timed. Board full width minus 20 pt margins with EvalBar hidden during rated play (shown only if hints on). Your clock + captured pieces under. Move chips row. Bottom toolbar: Resign (`flag`), Draw (`equal`), Hint (`lightbulb`, only if unrated), Flip (`arrow.up.arrow.down`). Game over: sheet with result, accuracy if computed, PrimaryButton "Review game".
4. **Review**: header card: two accuracy numbers side by side (You 86.4 / Bot 91.2) + counts row of badges (best 14, inaccuracy 3, mistake 2, blunder 1). EvalGraph. Board with EvalBar, best-move arrow and played-move arrow. CoachLine for the current move. Bottom: prev/next buttons (`chevron.left/right`, big targets), "Jump to next mistake" (`forward.end`), and "Retry this move" that turns it into a puzzle. Moves grid in a sheet detent.
5. **Puzzles**: rating at top (`numberXL`) + delta from last. Theme chips horizontal (Mixed, Mate in 2, Forks, Pins, Endgames, Sacrifice, …). Board. Prompt line: "White to move. Find the best move." Hint (`lightbulb`) and Skip. PuzzleResult card on finish. Session strip: last 10 attempts as small win/loss dots.
6. **My blunders**: list of positions from your games where you blundered, newest first, each row = mini board thumbnail (56 pt) + "Move 23, vs Level 6" + badge. Tap = solve it as a puzzle; solved ones move to a "Fixed" section. Empty: "No blunders saved yet. Review a game and they land here."
7. **History**: list grouped by day. Row: result word in `win`/`loss`/`inkSoft`, opponent, your accuracy, moves count, chevron. Swipe to delete. Toolbar `+` = Import PGN.
8. **PGN import** (sheet): large text editor in a `surfaceSunk` well, placeholder "Paste a PGN", Paste button (`doc.on.clipboard`), parse errors in `loss` caption under the field saying what's wrong and the line. PrimaryButton "Review this game".
9. **About**: plain list: version, "Free, no accounts, works offline", credits (Stockfish GPLv3 with source link, lichess puzzle database CC0, piece set licence), privacy line ("Nothing leaves your phone").

## Accessibility floor

Dynamic Type up to XXL without clipping (board shrinks, text wraps). VoiceOver: board squares read "e4, white knight"; badges read the class word. Contrast AA for all text tokens on `ground` and `surface`. Reduce Motion respected.

## Mock

`mock.html` / `mock.png`: Home, Game, Review, Puzzles at 393 × 852. Pieces in the mock are Unicode placeholders; the app uses a real licensed piece set.

## Name and icon

- Name: Endgame. Wordmark: SF Pro Rounded Heavy, tracking -1, `accent`, read from the bundle display name. Used on About.
- Icon: `icon/AppIcon-1024.png` (1024, no alpha), source `icon/icon.html`. A lone chalk king on violet, standing on a strip of chalk and slate squares (the last rank). Built from plain shapes, no piece-set art.

## Ready-made views (`design/Views/`)

Built against CoachCore, compile-checked for the iOS simulator.

- `BoardView.swift`: board, pieces slide on move, tap or drag to move, legal dots/rings, last move, check, arrows, classification badge, VoiceOver per square. `PieceImage` uses Assets `wK`...`bP` (`pieces/cburnett/`), glyph fallback.
- `ReviewScreen.swift`: whole review from a `GameReview`.
- `Screens.swift`: Home, PlaySetupSheet, GameScreen + PlayerStrip + MoveStrip + GameOverSheet, PuzzleScreen, BlundersScreen, HistoryScreen, PGNImportSheet, AboutScreen, RootTabs. Plain values and closures in, so app state stays with the builder.
