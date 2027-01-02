# Storyboard of the first hour

**For maintainers.** What a new player meets in the first hour, scene by scene, as the game is now (#1705). It names what the player should feel in each scene. The feelings are our intention: no new player has been watched, and no qualified person has read this page.

`tests/first_hour_words_tests.gd` plays these scenes and fails when a button in **bold** in the table is no longer on the screen. [What a new player sees](first-hour-screens.md) counts the buttons and lists the technical names.

## The line of the story

- **Hook:** an empty room, four machines and one order. What the player builds decides whether the order is on time.
- **First win:** one machine moved two steps closer. Eight promises are kept, and two without the move.
- **The moment to tell:** a lamp that nobody ordered, and two walkers in the fog. Only the player who packed it hears of them.
- **Setback:** The Rush Order. The good move of the last shift does not help here, and most players should lose something.
- **Way on:** the same shift again with a better plan, and after that a shop of one's own.

## The scenes

| | Scene | What the player does | What the player should feel | Why it is there |
|---|---|---|---|---|
| 1 | The door | Presses **Enter workshop** under a picture of the workshop | "I want to see what is in there" | The one picture that stands for the game. A browser also needs one press before it may play sound. |
| 2 | The title | Chooses **Design a small floor** or **Start your first shift** | "I know what to press" | One choice. The rest waits behind Show everything. |
| 3 | The empty room | Places four machines, sees the price of each, and presses Run | "This is mine" | The hook. Nothing is explained, so the floor is the player's own. |
| 4 | The order | Watches the crew carry the order from machine to machine | "Will it get there in time?" | The player sees walking, which is what the next scenes are about. |
| 5 | The result | Reads two sentences. **Build it again** or **Next: start your first shift** | "I can do that better", or "It worked" | A small win or a small loss that costs nothing. |
| 6 | Eight orders | Clicks a machine | "There are people here, and they wait for me" | The player meets the crew and learns to click. |
| 7 | The move | Moves Assembly to the taped tile for $100. May press **Record a prediction** | "Can such a small thing matter?" | The one idea of the first shift. |
| 8 | The wait | Presses Run and follows the first enclosure | Curious | Needed for the next scene. It runs at 4x at most, so that the player can watch. |
| 9 | The comparison | Presses **Compare the two results** | "Three minutes! From one move?" | The first surprise: the game also ran the shop without the move. |
| 10 | Your call | **Take the order** or **Say no** | "Now it is up to me" | The first choice without a right answer. With the extra order eight of nine promises are kept, and that counts as a good shift too. |
| 11 | The box for the hut | **Put a lamp in the box** or **Send it as it is** | "Why not?" | A choice with a price and no reward. Nothing points at an answer (#1714). |
| 12 | The end of the shift | Watches the rest and reads the report. Who packed the lamp is called by the hut first | Proud: eight promises, and two without the move. And for some: "Wait, that was my lamp!" | The first win, and the moment to tell a friend. Here the ideas get their names. |
| 13 | The next order | Presses **Next: The Rush Order** and reads what is wrong today | "Oh no" | The stakes: no parts, a person away, a machine that will stop. |
| 14 | The bad day | Runs the shop, and something is late | "I should have seen that coming" | The setback. Parts have to be there before the work can start. |
| 15 | The report of the bad day | Reads the cause. **Replay this shift** | "I know what to change" | A loss with a reason is an invitation. |
| 16 | The way on | Presses **Next: run your own shop** | "Now my own" | The game begins. |

On the clock alone, without reading, the first shift runs for 84 seconds at 1x and The Rush Order for 66. How long the scenes take a real player has not been measured.

## Scenes without a purpose

| Scene | Why it had none | What was done |
|---|---|---|
| The figures above the comparison (scene 9) | No order has left yet, so the page opened with "0 of 0 promises kept" and a row of zeros above the one line that matters | Gone for a new player in that comparison. A report opened at another moment keeps its figures. Everybody else still has them. |
| The details under both reports (scenes 9, 12, 15) | More than a thousand characters that answer a question nobody has asked yet | Behind **All figures of this shift** for a new player (#1711) |
| The four sites after The Rush Order (scene 16) | The player has just chosen "my own shop" and has to choose again, on a page that also offers the shift just played | Left: it is the page of the campaign, and people use it. Which site a new player should get is the owner's decision (#1693). |
| Two first buttons on the title (scene 2) | Both are a beginning, so the player has to compare them | Left for the same decision (#1693) |

Nothing has been removed. So the third point of #1705, no scene without a purpose, is not met yet: two scenes wait for the decision in #1693 (ACC-6360 stays open).

## What the storyboard shows

- The loss in scene 14 comes from parts that the player could have ordered at the start. The opening says so, in the description and in the alerts. Whether a new player sees it in time is the first thing to watch for in a [test session](../ACCESS_SESSIONS.md).
- From scene 13 on, the whole interface is there at once, a jump from 23 to 44 buttons and more. Nobody has measured what that does to a new player.

## The moment to tell a friend (#1714)

- Every new player gets the choice in the first shift, when the order question is answered and the first box is still in the shop. It costs $40, changes no delivery, and the card says that nobody will pay for it.
- The game does not say afterwards that there was another ending. Who sent the box as ordered did nothing wrong and is not told off.
- It is one moment, written by an AI agent. Testers have not been asked for theirs, and nobody has been asked the next day what they remember. Both questions stand in [Playtest feedback](../../Training/Playtest-feedback.md); the answers decide whether this moment stays.
