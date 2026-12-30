# Shared cases

**For anybody who made a case and wants others to play it, and for anybody who looks for one.** What stands in the shared library, how a case is made ready, and the rules proposed for it.

**Draft. The rules below are a proposal and nobody has agreed to them yet, so the library takes no cases from outside the project.** You can already make a case, check it and give the file to whom you like. This page is not legal advice.

## The cases

Every case is one file in [Training/library](../Training/library). In the game they stand in the workshop scenario library, under **Shared cases**. "Checked by" names a person who read and played the case as it is now; a case that changes after that counts as unchecked again.

<!-- list -->
| Case | Setting | Minutes | Licence | Maintainer | Checked by |
|---|---|---|---|---|---|
| Shelves for the reading room | An invented small workshop makes shelves for a town library. The order that the reading room opens with came in after two large ones, and its promise is the first to run out. The three machines stand far apart. | 25 | MIT | The project, as an example | nobody yet |
<!-- list -->

## Make a case ready

1. Build the floor in the site designer and choose **Save the plan**, or put a campaign together in the library with **Make a campaign**.
2. In the library, choose **Share a case**. Say where it happens and what it is about, how many minutes it takes, its licence and who looks after it.
3. If others wrote it with you, first read [Write a case with the people it is about](WRITING_TOGETHER.md). Name only people who agreed to the words.
4. Choose **Check and save**. The game says what is wrong, or saves one file. Anybody adds that file with **Import scenario pack**.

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
