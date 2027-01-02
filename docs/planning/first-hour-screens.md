# What a new player sees in the first hour

**For maintainers.** The [storyboard](first-hour-storyboard.md) tells the same hour scene by scene. This page counts what stands on each main page, says what waits for a new player (#1699), and describes the small floor that stands before any lesson (#1702). No new player has been watched with it yet, so the choice of what waits is a guess.

## The count

Buttons on each page at a first launch on Windows, with no saved game. `tests/calm_start_tests.gd` holds the same numbers and fails when they change.

| Page | Buttons in all | A new player sees | Waits behind **Show everything** |
|---|---|---|---|
| Title | 10 | 7 | Create, Load game, Credits |
| Learn | 19 | 7 | Role days, Method modules, six short lessons (*A part that failed*, *An ordinary day or a change*, *A visit before the design*, *Seconds out of a line*, *A lid that does not leak*, *A door and odd parts*), My next cases, My decisions and rules, A method for somebody else, My practice journal |
| Play | 10 | 5 | Industry Circuit, Today's challenge, Market, Container terminal, Play together |
| Train others | 8 | 5 | Run a live exercise, Cohort and course view, Team results |
| Create | 6 | 3 | Gallery of finished places, Make a campaign, Brand pack |
| The floor in the first shift | 44 | 23 | The desks, Lenses, Undo, Redo and Friday Rush in the Menu, and what the lesson itself holds back |

The browser build has no **Quit** and no **Play together**, so both of these pages have one button fewer. Settings and the pause menu are left whole, because people open them to look for something.

Together that is 53 buttons on the five menu pages, of which a new player sees 27. On the title alone it is three of ten, a little less than a third.

## Why this choice

Looked up on 2 January 2027 through a search tool that summarises pages, not read in full. The sources are advice from designers, and none of them tested a game like this one.

- A short first page is right when two things hold: what most people need stands on it, and the way to the rest is easy to see and says what is there ([Nielsen Norman Group](https://www.nngroup.com/articles/progressive-disclosure/), [Interaction Design Foundation](https://ixdf.org/encyclopedia/progressive_disclosure.html)). The second did not hold: the button gave only a number. Now it gives names.
- More than two levels lose people, so there is one press and never a second one behind it.
- A game should not ask for many choices before they mean something to the player, and the button to play should stand out most ([Apple, onboarding for games](https://developer.apple.com/app-store/onboarding-for-games/)).
- On Learn a new player keeps one of each kind that is short and needs nothing else first: the first shift, a hazard, a walk, a case, a bench, a dilemma and the situation of the day. Lessons of the same kind and pages that are empty until somebody has played wait.

Whether these seven are the right ones, only people who play it for the first time can show. That is a question for a test session after the launch.

## How a player gets the rest

- **Show everything** at the foot of a page brings its other buttons back, for good. It says how many there are and names three of them, because nobody presses a button without knowing what is behind it.
- **Settings, Menu pages** switches between "only what a new player needs" and "everything" for all pages.
- The title page is whole as soon as there is a saved game, because **Load game** is what a returning player looks for.
- On the floor, **Menu, Full interface** brings everything back. Every game after the first shift has the full interface from the start.
- Somebody who had the game before this change sees no difference.

## The small floor (#1702)

**Design a small floor** stands on the title under **Start your first shift**, and on the Play page for everybody. Which of the two is the first button waits for the owner's decision in #1693.

- The room is empty. The Build bar holds the four machines that the one order needs, and one line says what comes next. There is one goal: deliver the order on time.
- With machines in the far corners the order is late, and with a short path it is on time. The order is due after 80 minutes: of three layouts tried, one with a long path took 97 and one with a short path 75.
- The result says when the order arrived, how long the machines worked and how far the crew walked. It does not say what to do better, so that the player finds out. Its one big button starts the first shift.
- Who buys too many machines takes them back with **Undo**, which stays on the screen here and gives the full price back as long as the clock has not run and the floor was not loaded from a save. After that, and after a removal, whose credit Undo would take away, the game names **Remove**, for a part of the price, and **Restart**.
- Nothing of it is saved by itself, it leaves no note in the learner record, and there is no score. A lesson opened from a [link](../CLASSROOM.md#send-learners-one-link-to-a-lesson-1696) leads here as its next step.

## Technical names in the first hour (#1711)

A new player's first hour is the title, the small floor, the first shift and The Rush Order. `tests/first_hour_words_tests.gd` plays all four in English and Spanish and reads every label, button and hint on the screen. It fails when a name of this table stands there too early.

| Technical name | In Spanish | Where a new player met it | Now |
|---|---|---|---|
| Ghost | Ghost | Greeting of the first shift | After the comparison has shown what the move saved |
| Layout and walking distance | Distribución y distancia a pie | Ticket, before the shift began | In the report, after a shift with every order on time |
| Controlled comparison | Comparación controlada | Ticket, before the shift began | In the report, after a shift with every order on time |
| Material receiving and flow | Recepción de material y flujo | Ticket of The Rush Order | In the report, after the rush order was on time |
| People, cover and cross-training | Personas, cobertura y polivalencia | Ticket of The Rush Order | In the report, after the rush order was on time |
| Shared processes | Procesos compartidos | First line of the shift | "Three machines" |
| Layout result | Resultado de la distribución | Report | "The crew walked 239 tiles in all" |
| Equipment outage | Parada de equipo | Goal of The Rush Order | "One machine will stop" |
| Express kits | Kits exprés | Goal of The Rush Order | "Faster parts cost more" |
| Backlog | - | Ticket of The Rush Order | "Not started" |
| Trade-off | Balance frente a | Report | Behind **All figures of this shift** |
| Throughput | Rendimiento: | Report | Behind **All figures of this shift** |
| WIP | WIP | Report | Behind **All figures of this shift** |
| First-pass quality | Calidad a la primera | Report | Behind **All figures of this shift** |
| Rework | Reproceso | Report | Behind **All figures of this shift** |
| Blocked at output | Bloqueados a la salida | Report | Behind **All figures of this shift** |
| Invoiced | Facturado | Report | Behind **All figures of this shift** |

- The names of the machines (Cutting, Assembly) and of the materials (electrical kits) stay, because the player points at them.
- The report of these two shifts shows what happened, which promises were kept and the names. Opened in the middle of a shift it says how the orders stand, and a shift played again with a different question keeps the question, its targets and the answer.
- Who took the extra order in the first shift gets the names with eight of nine promises kept, as many as the shift began with.
- **More, All figures of this shift** has every line that stood there before.
- Everybody else, and every later shift, has the full report and ticket. The pages behind the Menu and the desks are not read by the test.
- Nobody outside the project has read these words yet. Which word a new player stumbles on is a question for a [test session](../ACCESS_SESSIONS.md).

## Before anything is removed

Nothing has been removed. The game sends nothing home, so nobody can count what players open. To find out what nobody misses, ask players in a [test session](../ACCESS_SESSIONS.md), and let the owner decide. Hidden is not the same as unwanted.
