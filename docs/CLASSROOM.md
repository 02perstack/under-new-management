# Classroom delivery

**For instructors and the IT person who helps them.** Two ways to run the game with a group:

- **[A case in your learning platform](#a-case-in-a-learning-platform-scorm-12-145).** Each learner plays one case, and the platform receives a score and completion.
- **[A class market](#a-class-market-on-your-own-computer-132).** Teams run competing firms from a browser, hosted on your computer.

Both work in tests. Neither has been tried on a real learning platform or in a real classroom, so do a dry run first.

New to the game? Start with the [training overview](TRAINING.md) or the draft [75-minute introductory session](INTRO_SESSION.md). To serve the whole game to a class or keep learner saves, see [self-hosting](SELF_HOSTING.md). The commands below run in a terminal, from the project folder.

## A case in a learning platform (SCORM 1.2, #145)

SCORM is a common package format for learning platforms. Export the [web build](DEPLOY.md#browser-build), then wrap one case around it:

```
godot --headless --path . --export-release Web <web folder>/index.html
python -m harness.scorm Training/rush-order.json --web <web folder> --out rush-order-scorm.zip
```

Upload the zip as a SCORM 1.2 package. The platform receives:

- **Score:** the percentage of the case's orders delivered on time, 0 to 100. It is the game result, not an assessed score.
- **Completion:** when the shift ends. A learner who leaves earlier stays "incomplete".

**The package is for practice, and its title says so.** The result is worked out in the learner's browser, so a learner can change it. That is why it sends no pass or fail. If you want one all the same, add `--pass-mark case --i-accept-that-learners-can-change-it` (the case's own [draft mark](PASS_MARKS.md)) or a number in place of `case`. A platform with a mastery score of its own may still turn the score into a pass.

Rules to know:

- The best score of a platform attempt stands, so replaying a case cannot lower it.
- Only the packaged case reports. Other games started inside the package send nothing.
- Opening the package again starts the case from its beginning.
- For a result that counts, use the [supervised route](#record-an-assessed-result-in-a-supervised-room).
- Fuller evidence stays in the learner record export in the game.

Open the package once on your platform before giving it to learners.

### A hazard lesson in a learning platform

Use `hazard:` and the lesson's id in place of the case file. The ids are in `Training/plant-hazards/`.

```
python -m harness.scorm hazard:machine-guarding --web <web folder> --out machine-guarding-scorm.zip
```

The platform receives "completed" after the learner's first answer, whichever it is. A hazard lesson has no score, so it never reports pass or fail. The package holds the whole game, so each one is large.

## Send learners one link to a lesson (#1696)

Where the browser build is on a website, add `?lesson=` and the lesson's id to its address. The game then opens that lesson in place of the title screen, without a menu or an account, and its last page offers one next step.

```
https://your-address.example/?lesson=machine-guarding
```

| Lesson | Where the ids are | Example |
|---|---|---|
| Hazard lesson | the `id` of each case in `Training/plant-hazards/` | `machine-guarding` |
| Case file | the keys of `Training/cases/method-cases.json` | `the_faster_machine` |
| Method module | the file names in `Training/modules/`, without `.json` | `ma12-mtbf-mttr` |

- Write the id exactly. With an unknown id the game opens its list of lessons and says so.
- The link only chooses a lesson. It cannot carry text, start or change a saved game, or open anything that the game does not list for every player. What the learner answers is kept on their device, as always.
- A browser that has not loaded the game yet still asks before the download. Nobody has tried such a link with a class yet.

## Record an assessed result in a supervised room

Use this when a result counts for something. The evidence is **your own judgement of how the learner reasoned**, not the number the game shows. Nobody outside the project has tried this text yet, and no assessment specialist has reviewed it.

**Before**

1. Use a computer you control, with the game started by you. Turn on **Settings → Trainer controls**. Give each learner a record of their own: open the learner record, press **New learner on this computer**, confirm, and type their name or course number. The record of the learner before stays in **Cohort and course view** on that computer, where the next learner can open it too. Then start a new game, because a saved one goes on counting for whoever plays it.
2. Choose the case, and tell the learners which one it is and that you will ask for their reasons.
3. Decide who watches. One assessor can follow about four learners. That number is a starting point, not a tested limit.

**During**

4. Stay in the room. Watch what each learner looks at before a decision, and ask "Why this, and what do you expect?" at least twice. Note the answers.
5. The learner plays the case to the end without help. If you help, write it down.

**After**

6. **Score at once,** at that computer, on the shift report and before another run starts. Press **Score this run (process rubric)**: nine criteria, each 0, 1 or 2. Leave a criterion open if you did not see it. An open one is "not assessed", never zero, and the total stays pending. Press **Save this assessment to the learner record**.
7. Choose **Export learner record** and take the file yourself. Import it on your own computer in **Cohort and course view**. For a large class, see [below](#collect-the-results-of-a-large-class).
8. Keep your notes with the date, the version on the title screen, the case, your name and the learner's.

**What is recorded:** the levels you gave, the total, and the time. The game does not record who the assessor was, so your notes must.

**Who may correct it:** only the assessor, or the person your organisation names. Before you start another run, press **Back to shift results** and score the run again: the earlier assessment stays in the record and the latest one counts. If you already took the file, take it again. Later the game cannot score that run again. Then write the correction in your notes, with the date and the reason.

**What this does not give you:** the file on the learner's computer can be edited, so your imported copy and your notes are the record. It is not a certificate, and the [pass marks](PASS_MARKS.md) are drafts.

## Collect the results of a large class

1. Put the learners' exported records in one folder on your computer.
2. Open **Cohort and course view** and press **Read a folder of learner records**. This needs the desktop version: in a browser you can only import one record at a time.
3. The page counts the files while it reads. **Stop reading** keeps what was read and names the rest. Opening another page also stops it.
4. Read the list at the top first. It names each file that was damaged, repeated, older than another result of the same learner, or from a version the game cannot read. Nothing is taken from a damaged file, so ask for it again.
5. Below it you see each case for the whole class, and then one line for each learner and case, by name. There is no ranking, because differences between learners can be chance.
6. **Back** leads to the cohort view. It shows 50 learners at a time, by name; a button opens the next 50. The mean of each case counts the whole class.

The records are added to the cohort on your computer. Folders inside the folder are named but not opened. This was tested with a thousand generated files, not with a real class.

## Hazard lessons with a group

1. **Prepare.** Turn on **Settings → Trainer controls**. Each lesson then has **Save the facilitator guide**, with a session plan, the answers, discussion questions and sources, in English or Spanish. It contains the answers.
2. **Play.** Each answer a learner presses is kept in the learner record on their own computer, without a score.
3. **Collect.** Learners set their name and choose **Export learner record**. You import each file in **Cohort and course view**.
4. **Report.** Open **Hazard training report** there. Type the client or group name, then save a page to print or a CSV with every answer. An installed brand pack adds your name and logo.

The report shows each learner's first answer, and for each lesson the answer that is worth talking about. It names people, so agree first with the client and the learners who may see it.

It supports site training. It does not replace training on the site's own hazards and procedures, and it does not certify anyone. No qualified person has reviewed the lessons.

## Rehearse before the first group arrives

Open **Train others → Run your first session → Rehearse with a pretend class**. It takes about ten minutes and needs no learners.

- Eight moments come one after another, among them a silence, six different answers, a joke and an argument.
- Say your sentence aloud, choose what comes closest, and see what the class does.
- In the silence, the seconds are counted. Wait as long as you would in the room.
- The advice at the end follows your choices. Nothing is saved or scored.

The class, its names and its answers are invented. No trainer has tried the rehearsal, so treat the advice as a draft.

## See the wrong ideas a class shares

After a lesson, the useful question is not who was wrong, but which idea stood behind the wrong answers.

1. Import the learners' records in **Cohort and course view**, and open **Wrong ideas that learners share**.
2. Each idea says how many learners share it, out of those who met it. A learner counts once, with the first answer to each task. No names are shown, and an idea appears only when two or more learners share it.
3. Press an idea to open its activity: three steps, five or six minutes. For a method lesson, a button opens the task that was built to show the idea.

The ideas come from the hazard lessons and the method lessons. Lessons that were finished in an older version of the game do not name their ideas, and case files and role days are not counted. The activities are drafts: no trainer has tried them, and no qualified safety person has reviewed them.

## Start the discussion after a shift

The debrief board opens from the shift report, and at the last step of a timed workshop. Its first part starts the talk.

1. **Three moments to talk about.** The game compares what each group did with its orders, floor, people, buying, queue rule and quality holds, and names the three points where the groups differed most, with the reason. When fewer than three differ, it adds a point where everybody did the same, because an idea that nobody said aloud is worth a question too. Press a moment to see every group's choice, its result and a question to open with. For your own shift, **Show on the floor** opens the place where it happened.
2. **One line from everybody.** Choose one of five questions, pass the keyboard round, and let each person add one line before anybody speaks. The lines then appear without names and in alphabetical order. Press a line to get a follow-up question for the whole room; press again for another one.

The three moments compare the results of your groups when you have imported at least two for this case at the same minute (**Team results**, which has the same button). Otherwise they compare your shift with its unchanged Ghost. The results stand beside the choices; whether one caused the other is for the group to argue. In a small group, handwriting is hidden but a turn of phrase can still give somebody away, so never ask who wrote a line.

After a timed lesson the board opens with the lines only. No trainer has tried the questions with a class.
## A demanding live exercise

For instructors with people in the room. Every tool is on **Train others → Run a live exercise**. No instructor has tried them with a real group yet.

### Plan a fault that the team does not expect (#1569)

1. Start a session with **Run a workshop**, and press **Shift+F8** while the team is not looking. The instructor's panel opens and the clock stops. Nothing on the team's screen mentions this key.
2. Choose a fault: a machine breaks down, the power fails, the stock count is wrong, deliveries on the road come later, or someone falls ill. Choose what it hits and in how many minutes of the shift it arrives. An exercise has at most eight.
3. Close the panel. The fault arrives like any other trouble. A breakdown shows when the machine finishes its batch, and a later delivery waits until something is on the road. The unchanged Ghost gets the same fault, so the comparison stays fair.
4. The last step of the session, or **End session**, shows the debrief board. It names every planned fault with its minute, what the team met and one question. The printed debrief and the exported timeline name them too. If the game was saved in the middle and is opened later without the session, the shift report at the end of the shift names them. A session of a lesson has no floor to review, so it cannot have planned faults.

Do not tell the team beforehand that a fault may come if that is part of the exercise, but do tell them at the review that you planned it.

### Take the controls away (#1584)

In the same panel, choose how many real minutes the team gets to prepare and how many minutes of the shift it will only watch. During the preparation the clock of the shift stands still. The team opens **Instructions for the crew** and chooses what the crew does alone: repair, service, order material. It also names the leads and their limits, because an instruction that nobody may carry out does nothing. A spare part for a repair costs $150 of the floor lead's limit.

Then no key or click reaches the game. The session's bar still answers to the mouse, a finger, the keyboard (Tab and Enter) and a controller (the shoulder buttons and A), so you can pause or end the session. Shift+F8 lets you give the controls back early; that needs a keyboard. Afterwards the team sees which instruction worked, which did not and why, and which trouble lasted because nobody had been told what to do. An instruction that was still waiting, for a part or for a free machine, counts as one that did not work, also when it had worked for another machine before; then the review says both. A power failure is listed as trouble that lasted: there is no instruction for the restart.

### Chair a weekly review (#1590)

**Weekly review** is on the same page and on the People desk. It is about the shop that is on the floor now.

1. Give each measure one owner by name. Leave a measure empty to keep it out.
2. Open the review and ask: who has a red line? Whoever says red now, before you ask, gets the credit on the page.
3. Press **The chair asks for the lines** and go round. The owner says green or red first, and then the figure shows. The owner names the help that is needed and one action.
4. If you like, send one lesson to another team. The next review asks whether they used it.
5. Close the review. It closes only when every owner has an action.

Play on. The next review brings every action back and asks whether it is done. The record is part of the saved game, so save the game to go on next week. It contains the names you typed.

### Let one learner inherit another's shift (#1580)

1. The first learner stops, for example when the time of the workshop is up, and chooses **Hand this shift on**. The learner writes a note: up to eight lines, each about a machine, an order, a material or the shop as a whole. The game does not say what is wrong or what is missing.
2. **Save the shift with this note** makes one file. Take it to the second computer. It contains the name in the note.
3. The second learner chooses **Open a shift that somebody left you** and stands on the real floor with only the note. What the note left out turns up ten minutes later, as news in the log.
4. When the second shift is over, the learner opens **The note I was left** and compares it with what was needed. Both learners read the page together, and you can print it.

A case ends when every order is delivered, so hand on a shift that still has open orders. In a campaign, a finished shift can be handed on too: the second learner starts the next one. The game knows what a line is about, not whether it is right. That is for the two of them to talk about.

### Question a learner aloud (#1575)

Turn on **Settings → Trainer controls**. After a shift, a role day or a dilemma, **Question the learner aloud** sets three questions beside each decision that the learner made. Print the page and leave the screen. If the learner wrote a prediction before the case, it is on the page too.

Ask one question at a time and wait for the answer. Then choose **Judge the answers**: write the reason, your name, and one of three levels. The judgement goes into the learner record beside the attempt and is exported with it. It changes no score, and a later judgement does not replace an earlier one. The questions are drafts that no instructor has tried, and a judgement is not a certificate.

### Play a case with people (#1587)

**Play a case with people** has three scenes from the game's dilemmas: a sales manager who wants another number, a crew that must hear what went wrong, and time off that was promised. Print the sheets, or let each player read one card on the screen while the others look away. The people who watch get three questions.

One player in every scene has a reason to stay silent. Do not say so before the talk; ask at the end who noticed. Then enter what was decided aloud, and the case goes on from that choice. Tell the players beforehand that they play a role and may stop at any time. The cards are drafts that nobody has reviewed.

## A class market on your own computer (#132)

Each team runs a firm and competes for the same customers. Students join from a browser and install nothing.

![The market screen with customer markets, orders, sales and cost figures](media/market.png)

That is the page with every figure in the single-player market. Students see a simpler web page.

```
UnderNewManagement.exe -- --market-host teams=6 rivals=2
```

From source: `godot --path . -- --market-host teams=6 rivals=2` (add `--headless` for no window). Starting takes some seconds.

| Option | Default | Meaning |
|---|---|---|
| `teams` | 2 | Firms run by students |
| `rivals` | 0 | Firms run by the computer. Teams and rivals together: 2 to 30 |
| `seed` | 0 | Class seed for demand swings and late suppliers; 0 for none |
| `shifts` | 65 | Shifts in a round (65 is a quarter) |
| `port` | 8910 | Port students connect to |
| `folder` | `user://market_session` | Where the session is saved |
| `lang` | `en` | `en` or `es` |
| `bind` | `*` | Network address to listen on; `127.0.0.1` for this computer only |

The window shows the address students open, and your instructor code. Join as instructor with that code to see one join code per firm and role, and to run each round. Windows may ask to allow the app on your network: allow private networks only.

- **Roles:** Sales sets price and customer markets; Operations buys the fixture and machine upgrade; Purchasing picks the supplier. Several students may share a code.
- **Late orders** are paid 70% of their price (#1105), so cutting price to win volume you cannot deliver on time costs money.
- **Late firms lose customers** (rules version 4). Customers judge the last three weeks of deliveries and what is still overdue. Below 75% on time, part of a firm's new orders goes to no firm, until it catches up.
- **A team that sends nothing** keeps its last price, markets and supplier.
- **Rounds** run when you press the button. A 30-firm quarter takes about 6 minutes, and pages answer slowly meanwhile.
- **Saving:** every accepted decision and every finished round. Start again with the same `folder` to continue; the saved teams, rivals, seed and round length are kept. A host stopped mid-round reopens at the last finished round. Use a new folder for a new class.

### More than price: what teams can do besides the decisions

All of this is on the same web page and optional. A class that ignores it plays the market as before.

**Study a rival (#1736)**

1. Under **Public facts** you choose what teams see of each other. The button *Only what can be seen from the street* leaves price, advert, the customers a firm serves and the machines it bought. The market has no hiring, so machines are the sign of a firm that grows. A team always sees its own results.
2. Each team writes **its own aim**, which the others cannot see, and before every round a **guess** about the next firm: its aim, what makes them think so, and what it has decided not to do. You see whose guess is missing.
3. **End the market and show the aims** closes the market for good. Everybody then sees each firm's aims beside the guesses, and the policy of each computer rival.

An advert changes nothing for the customers. Ask the class which advert was only talk.

**Face a board (#1742)**

1. Press **Open a meeting of every board** between two rounds. Three seat codes for each team's firm appear in your list. Give them to other students.
2. The page offers the board short questions from the firm's own last results, such as *You won 20 orders and delivered 9. Why sell what you cannot make?* A seat picks one or writes its own, three in all.
3. The team answers and says why it keeps its plan or changes it. Only then can the seats vote.
4. When you run the next round, the votes count. If more seats refuse than agree, the team must have changed its plan. If it did not, the firm plays its last plan again, buys nothing and pays $3,000 for an adviser. So a board can also refuse a plan for being too safe.
5. The **minutes** keep the questions, the answer, the votes and the plan before and after.

**Agree with another firm (#1739)**

| Agreement | Holds | What it brings | Each side promises |
|---|---|---|---|
| Buy steel together | 2 rounds | Steel from Standard costs both 10% less | To buy all sheet stock from Standard |
| Pass on the customers we lose | 2 rounds | Customers who give up on a late firm go to the partner, not to nobody | To pay 10% of the price for every order the partner sends |
| Buy machine upgrades together | 1 round | Both get 15% of the price back | To buy an upgrade in the next round |

- One firm offers and writes what it promises in its own words. The other accepts and writes its promise, or refuses.
- **Breaking it:** a firm can leave from the next round on. Its partner is not told and finds out when the round is over. Buying steel from Express, or not buying the machine, also breaks the promise. The partner of a firm that leaves the steel agreement pays 10% more for that round.
- **The market remembers:** everybody sees how many agreements each firm kept and broke. For each broken one a firm puts down $5,000 with its next agreement. The money comes back if it keeps that one and goes to the partner if it does not. Computer rivals keep their word, never buy machines together, and refuse a firm that broke an agreement.
- There is no agreement about prices or about who serves whom. The page says why. That remark is general and no lawyer has reviewed it.

**Bring in a new rule (#1745)**

You choose one of three rules and the round in which it starts: guards on every machine or a carbon figure for every order (both for trade accounts), or proof of where the steel comes from (for urgent orders). It needs at least two rounds of warning.

| Two rounds before | One round before | From its first round |
|---|---|---|
| Every firm reads a short item in the news. It does not say that a rule is coming | The rule is published, with its date | Every order of those customers has to meet it |
| Getting equipped costs $8,000 | $14,000, or papers can be arranged | $24,000, or papers |

- **Three ways to comply:** equip the factory, which also makes those customers prefer the firm by 15%; pay $45 for papers with every order; or stop serving those customers. A firm that does nothing pays $120 with every order it delivers to them.
- **The comparison:** from the first round of the rule, you see when each firm started, what it paid and what it has earned since the first signs. Teams see it when the market has ended.
- The computer rivals differ: Quality leader reads the signs, Steady follower waits for the notice, and Price cutter is surprised.
- The single-player market does the same in every year: signs in the second quarter, the notice in the third and the rule in the fourth. From the second year on the signs sometimes come to nothing.

The rules and all amounts are invented for the game. They say nothing about a real law, and nobody with knowledge of the law has reviewed them.

**Play a bad year again (#1748)**

1. End the market. The page names the firm that earned the least and the round in which it did worst.
2. Choose a team that did not run it and press **Open the replay**. That team's own codes now open the weak firm at the start of its worst round.
3. Run the rounds as before. The events are the same. Computer rivals follow the same policy, and the other teams' firms repeat the decisions they made then; what they can no longer pay for is left out. Agreements and board votes are not repeated.
4. A table shows the first time and this time, round by round. The first history is never changed. When the last round is over you can open another replay for another team.

The single-player market offers the same after a year: the weakest firm's worst quarter, or your own.

**A cheap rival in the single-player market (#1673)**

A new single-player market also has a small workshop. It sells worse parts for $500 to buyers that none of the four firms wants, and it gets better every year. Trade accounts start to buy there when 65 of 100 of its parts are good.

- Left alone, it takes its first trade orders in the third year. If you serve only urgent buyers or ask more than $900, it learns faster and can arrive in the second.
- The answer is a simple line for its buyers. It costs $6,000 a quarter, and $12,000 once trade accounts buy from the workshop. Started in the first or second year of a market in which you otherwise left it alone, it keeps the workshop out for years. Later it only slows it down.
- After each year the page shows how the workshop grew, names the last year in which you could have kept it out, and says what would have happened then.

The class market has no such workshop, and a market that was started before the game had one goes on without it. The amounts are invented, and nobody has played it for several years yet.

### What is exposed

The host is off unless you start it, and stops when you close it. The [comparison of ways to encrypt it](SECURITY_REVIEW_MARKET.md#ways-to-protect-the-traffic) says why it still uses plain HTTP.

- Anyone who can reach your computer on that port can open the join page.
- Traffic is **plain HTTP**. Someone watching the network can read join codes, including yours, and act with them. Use a network you trust, never public Wi-Fi, and do not forward the port to the internet.
- A code is the only authority. There are no accounts, and no student names are asked for. Teams can type short texts (a guess, an aim), which are kept in the session folder and shown to the class at the end; the page asks them not to write names.
- Someone on the network can slow or block the host by flooding it.
- Requests are limited to 8 KB, two addresses and plain JSON; no objects are decoded from the network. No file on your computer is served.
- Only this computer and private networks (10.x, 172.16–31.x, 192.168.x, link-local, IPv6 unique-local) are answered; a connection from any other address is closed. This is a backstop, not a firewall: still use `bind` and allow private networks only.
- The session folder holds the codes. Treat it like a password list.

### Running it for a class: security notes for providers

Training providers host the market themselves. Its [security self-assessment](SECURITY_REVIEW_MARKET.md) was done by an AI tool and is not independent. Before a class:

- **Network:** a private network you control. Never public or guest Wi-Fi, and never forward the port or put the host on the internet.
- **Listen on one adapter:** add `bind=<this computer's LAN address>` so the host does not also listen on a VPN, hotspot or public adapter. Allow the app through the firewall for private networks only.
- **Keep the instructor code off the network:** open the instructor page on the host computer itself at `http://127.0.0.1:8910` (or your `port`). Only team codes then travel over the network.
- **Open by number:** students type the address the window shows, such as `http://192.168.1.20:8910`. Computer names (`http://teacher-pc:8910`) are refused, so a web page elsewhere cannot pose as the host.
- **One computer, 16 connections:** a computer that opens more is refused. Several students sharing one computer and one browser is fine; students behind a router that gives them all one address share the 16.
- **New class, new folder:** codes never expire. A new `folder` gives new codes and leaves the old ones useless. Delete a finished class's folder when its results are no longer needed; it holds codes but no names.
- **Codes stay out of the log:** the window shows the instructor code. Without a window (`--headless`), the codes are in `codes.txt` in the session folder. Do not share either while the class runs.
- **Before the port opens,** a page in the window says what others on the network can read. Nothing listens until you choose to start.
- **Not allowed on your computers?** An administrator can [switch every network feature off](DEPLOY.md#switch-off-every-network-feature).
