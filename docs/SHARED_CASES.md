# Shared cases

**For anybody who made a case and wants others to play it, and for anybody who looks for one.** What stands in the shared library, how a case is made ready, and the rules proposed for it.

**Draft. The rules below are a proposal and nobody has agreed to them yet, so the library takes no cases from outside the project.** You can already make a case, check it and give the file to whom you like. This page is not legal advice.

## The cases

Every case is one file in [Training/library](../Training/library). In the game they stand in the workshop scenario library, under **Shared cases**. "Checked by" names a person who read and played the case as it is now; a case that changes after that counts as unchecked again.

<!-- list -->
| Case | Setting | Minutes | Licence | Maintainer | Checked by |
|---|---|---|---|---|---|
| Shelves for the reading room | An invented small workshop makes shelves for a town library. The order that the reading room opens with came in after two large ones, and its promise is the first to run out. The three machines stand far apart. | 25 | MIT | The project, as an example | nobody yet |
| Who was here in the night? | An invented workshop finds its saw warm three Mondays in a row. One story in three shifts, with clues for up to three players. It is about getting ready before the machine has to stop. | 75 | MIT | The project, as an example | nobody yet |
<!-- list -->

## Make a case ready

1. Build the floor in the site designer and choose **Save the plan**, or put a campaign together in the library with **Make a campaign**.
2. In the library, choose **Share a case**. Say where it happens and what it is about, how many minutes it takes, its licence and who looks after it.
3. If others wrote it with you, first read [Write a case with the people it is about](WRITING_TOGETHER.md). Name only people who agreed to the words.
4. Choose **Check and save**. The game says what is wrong, or saves one file. Anybody adds that file with **Import scenario pack**.

A pack can also hold [your company's own text on a decision](ROLE_DAYS.md#your-companys-own-text-on-a-decision-1678). Take it out before you share the pack outside the company.

## Tell one story over several cases

A campaign becomes a **season** when you give it a story. In **Make a campaign**, choose a scenario and then **Story and clues**.

- **One story.** Write what players read before and after each case.
- **Clues that need several players.** Give each player, up to four, another clue. After the shift the game shows a player only their own, so they have to talk to each other. Somebody who plays alone sees every clue. The game sends nothing between players.
- **A question.** It is accepted only when at least two players have had a clue. Players may try as often as they like, and the season goes on without the answer. The answers are not readable in the file at a glance, but somebody who wants to find them out can.
- **Room for ideas.** Players write an idea in the report and save it as a text file, which they send you themselves. Under **The season** you say where they can send it, and what you answered to earlier ideas.
- **The next part.** To go on after some weeks, add scenarios at the end with **Edit campaign** and share the file again. Players who import it keep their place.

"Who was here in the night?" is an invented example with three cases.

## What the check finds

The game and the test suite use the same check, `game/sim/case_library.gd`. It refuses a file that

- does not open as a case, or holds scripts, files or web addresses
- does not say its setting, length, licence and maintainer
- names people without saying that they agreed
- holds an e-mail or web address
- cannot be played to the end of its shift.

It cannot tell whether a case is true, fair or worth the time. That takes a person, and the list says when nobody has done it.

For the files in the folder, run `python -m harness suite case_library_tests`. It names each file and what is wrong with it.

## Proposed rules

1. **Your own work.** Share what you wrote, or what its authors allow you to share under the licence you choose.
2. **One of three licences:** MIT, Creative Commons Attribution 4.0 or Creative Commons Zero 1.0. With each of them everybody may play, change and pass on the case, also for money. Under the first two, your name stays with it.
3. **No real people or places without their consent.** Leave out names of colleagues, customers and sites. Say when figures are invented.
4. **Safety, legal and health content is a draft** until a named specialist has read it. The case says so.
5. **Every case has a maintainer** who is named in it and answers questions about it. A case without one is marked or leaves the list.
6. **Who checked it is written by somebody else.** The author does not check their own case. The entry stands in `Training/library/checks.json` with the name, the day, what the person did, and the fingerprint of the file they checked.
7. **A case can leave.** Its maintainer, or a person who is named in it, can ask for that. Copies that others already have cannot be called back.
