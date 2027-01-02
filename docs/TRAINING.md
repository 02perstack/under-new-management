# Training with Under New Management

**For training managers, facilitators and educators.** This page says what you can run today, how to try it, how learners are assessed, and how far to trust the content.

Under New Management is a free, open-source factory simulation. Learners run a shift, decide what to do about late orders, broken machines, people and cash, and see what each decision cost. The value is in the discussion afterwards: what they saw, what they decided and why.

## Before you decide

| Question | Answer |
| --- | --- |
| What does it cost? | Nothing. The game and its training material are free under the [MIT licence](../LICENSE). |
| Can I download and install it? | Not yet. It is a development preview with no published download, so someone has to [run it from source](../README.md#play-it). |
| Has it been used with real learners? | No classroom trial is recorded. Learning results have not been measured. |
| Have experts checked the content? | No. The method and hazard lessons are drafts, labelled "not reviewed" in the game. The [review policy](REVIEW_POLICY.md) says what "reviewed" means here. |
| Does it certify anyone? | No. Use it for practice and discussion. It is not a qualification, a competency check or a substitute for site safety training. |
| What do learners need? | A desktop computer, a keyboard and a mouse. Development used Windows 11, and other systems are untested. [Minimum hardware is not established](LAUNCH_GUIDE.md#system-requirements-as-far-as-known). |

## Try it in under an hour

1. Start the game and choose **Train others → Workshop scenarios → The Rush Order → Start selected case**.
2. Before you change anything, write down what you think will happen to the rush order.
3. Run the shift. Buy parts, train someone or move a machine, as you see fit.
4. Open **Menu → Shift report**. It compares your shift with the **Ghost**, a copy of the same factory that got none of your decisions.
5. Ask: which decision made the difference, what did it cost, and what would you try next?
6. Before the end of a shift, let learners design a test: **Run Ghost experiment** in the shift report first asks for a question, a measure and the result that would change their mind. The report answers by the learner's own rule, and **My earlier tests** lists what each test ruled out.

The [workshop pack](../Training/Workshop.md) has a brief, debrief questions and a marking guide for this case and others. It allows 30 to 45 minutes a case.

## What you can run today

These work in the current source build and have automated tests. None has been tried in a real classroom.

| Tool | What it does | Where |
| --- | --- | --- |
| Your first session | What you need, how long each step takes and what to do | **Train others → Run your first session** |
| Workshop scenarios | More than 40 single-shift cases on flow, quality, stock, dispatch, cash and cover, each with its topic, group size and planned minutes | **Train others → Workshop scenarios** |
| Timed workshop | A brief and five timed steps: predict, run, compare, replan, discuss. Two sessions are ready (20 and 15 minutes), and any scenario or method lesson can be one. **Time plan** shows what to cut or add when the time changes | **Train others → Run a workshop** |
| One request, three levels | One customer request, decided as supervisor, plant manager and chief executive | **Train others → One request, three levels** |
| Case files | Eight problems, four decisions each. The game names the method only after the learner passes | **Learn → Case files** |
| Daily situation | The learner picks one of five habits, such as looking before acting, and meets one short situation a day. Ten for each habit, then they come again. A missed day costs nothing. A draft: no trainer has agreed the five habits yet | **Learn → Today's situation** |
| Next cases | Three cases that test the kinds of mistake a learner made in hazard lessons, case files and daily situations, each with its reason in one line. The learner can choose any other case. A mistake leaves the list when another case of its kind goes well; the same case again does not count. An AI tool sorted the answers into nine kinds; no trainer has checked that | **Learn → My next cases** |
| The same bench, ten times | One invented bench with ten layers of waste, from a walk of 150 seconds to a look of 2 seconds. The next layer opens only after timing shows a gain larger than its doubt, so small gains need more timing. All ten changes stand on one page at the end. A draft | **Learn → The same bench, ten times** |
| An ordinary day or a change | Thirty invented daily figures to look at, then ten days to react to or wait out. The same days are then shown three ways and over 200 days. Three short lines follow: something has really changed in some of them, and the last page shows how much to correct. Nothing is saved. A draft, not reviewed | **Learn → An ordinary day or a change** |
| A visit before the design | A bicycle repair shop orders a bigger tool cabinet. Watch three of five moments in the shop, then choose where the product stands, what it holds and what happens at closing. The need is in what people do. Nothing is saved. A draft, not reviewed | **Learn → A visit before the design** |
| A part that failed | The inner ring of a failed ball bearing with three marks: a pit, a row of dents and a burnt band. The learner turns it and links each mark to a cause. Nothing is saved. A draft from an SKF article; no fitter has checked it. | **Learn → A part that failed** |
| Seconds out of a line | One line with one product and four changes that take seconds out of it. The cost per piece is worked out from price, wages, seconds and scrap after each change, for a short and a long run; a new press wins only the long one. Invented figures, nothing saved, a draft | **Learn → Seconds out of a line** |
| A lid that does not leak | A design with six settings found by trials that change one thing each. A notebook keeps the whole setting beside every result and states only what the trials rule out. An invented rule, nothing saved, a draft | **Learn → A lid that does not leak** |
| A door and odd parts | A slamming door, a small budget and parts made for something else. An answer is judged by the sums of what its parts pull, drag and cost, so several unlike sets work. A working answer is copied as a short text that another player types in. Invented figures, nothing saved, a draft | **Learn → A door and odd parts** |
| Stop at each decision | The shift again, decision by decision, each with the cash, the load, the next promise and the alerts that could be seen just before it. Nothing that came later is shown. The learner marks missed clues in the private practice journal | The shift report → **Stop at each of my decisions** |
| Decisions and own rules | The learner's decisions with their reasons. A kind of mistake that came back in three cases is pointed out, and the learner writes a rule against it. Later decisions ask whether the rule was kept; for lessons, the first answers to new cases show it. Everybody who uses this computer shares the journal; a rule is followed up only with the learner record it was written with. Nobody marks it | **Learn → My decisions and rules** |
| A method for somebody else | The learner writes one page of steps. A second person follows it on the same computer, one step at a time, and notes where it fails them. The writer reads the stops and changes the page. Give a harmless task that the second person does not know. Nobody marks it | **Learn → A method for somebody else** |
| Intent before a shift | The learner writes the purpose, the result and what the crew may decide alone. The crew does exactly that: it acts, asks or does nothing. Standing stock rules and the dispatch lead go on, unless the page says "Ask me first" for material: then each request stands under Alerts. "Ask me first" for a repair or a service also holds what a daily meeting handed over; it asks once in the log. An amount limits them too. The page holds through an unattended night; then the limits, the queue rule and the leads are as they were before, except what was changed by hand. Afterwards the page lists each gap with everything it led to. Every page given stays in the journal until somebody deletes it there. The crew acts on the choices and the amount and cannot read the sentences; talk about those with the learner | **Shift plan → State my intent**, then **Shift report → What came of my intent** |
| Follow up at work | One action, a date and who will ask about it. The game brings it back on that date and saves a page for the manager. Also one measure before a change, after it and sixty days later, drawn as three bars, with what kept or lost the gain. It stays in the private practice journal | The end of a lesson or role day → **Agree an action or check a measure** |
| Thanks for good work | The supervisor names something the shop recorded, says what it did for somebody where the records show it, and chooses whether the crew hears it. Each person likes either an audience or a quiet word. The page shows the reaction in words, without a score. A thank-you that fits lets the person ask, five shifts later, to learn a new step. The reactions are written for the game, not taken from a study | **People desk → Say thank you**, also from the shift huddle and from a person's page |
| A win at somebody's expense | The result of every role day, dilemma, teaching shift, campaign shift, shared factory and Casual Factory run checks whether somebody was hurt, worked beside an open danger or went on working exhausted. Then it names that person and the cause before any figure and says that the day is no win; otherwise it says that the records show nobody. The goals that were met stay met, and a campaign that was completed stays completed, but without award, music or stars. Exhaustion is a number in the game and says nothing about health. The rule and its words are a draft that nobody has reviewed | The result of any day, and **Shift report** |
| Standards of the crew | Everybody here proposes a standard for good work, and the crew chooses three without a vote of the learner. Now and then one slips and a colleague sees it. Left alone, the colleague says so, sooner each time. A learner who is quicker takes that away: the page says at once what it changed, and in the end nobody speaks up any more, until the learner asks who says it next time. None of the standards is about a danger; that is said at once by anybody. The standards and scenes are drafts that an AI tool wrote, and the minutes are game assumptions | **People desk** or **Shift huddle → The crew's own standards** |
| Who got which chance | The game counts for each person in how many shifts they were trained, held a post, worked overtime or were heard. After sixteen shifts, a game year, the shift report and a page show what stands out: one person with more than half of something, or somebody who was here and had none of the four. Overtime counts in the shift in which it is worked, and all sites are counted together, with the site beside each name. The page does not know why, says so, and ends with questions. Nothing else in the game uses the numbers. The words are a draft, and a case on unequal chances, written with people who have lived it, is still missing | **People desk → Culture → Who got which chance** |
| Pay for a year | You agree the level of the wages for sixteen shifts, a game year (the last chapter of a campaign ends it sooner, and the page says so), and can add a bonus for each good shift or a share in the year's profit. A bonus can go wrong: people speak less about problems, and a missed one sets them against each other. The page shows who left, deliveries on time, cost and profit of each year together. All figures are invented, and nothing here describes the law on wages | **People desk → Pay for a year** |
| Signs of tiredness | In a campaign a person on a long stretch of work first answers shortly, then leaves a tool behind, then avoids a talk, all before a batch takes longer. A talk that helps or a break is noticing. After 45 minutes without either, a step is left out and ten minutes of work are done again, once a shift at most. The levels are game assumptions; nothing here describes or measures the health of a real person. Firms in a class market run without it, because nobody is on their floor to notice | **People**, and a talk with the person |
| A broken promise | In a campaign a promise to come back to somebody holds until the end of the next shift. Broken or forgotten, it costs as much trust as three good talks gave, and gains are halved until a later promise is kept. The person names the shift in the next talks, and again every ten shifts. Lessons and role days keep their own figures. The numbers are game assumptions | A talk about hours and absence with a person in **People** |
| The gap somebody leaves | In a campaign the others speak about a person who left, on the first days and weeks later. Work that nobody else had mastered takes about 30% longer, and comes back only over twelve shifts in which somebody does it. A course or a new hire does not shorten that; practice beside the person before they go does. The figures and the sentences are written for the game, not taken from a study. Firms in a class market run without it | A person under notice in **People**, the goodbye, and the **Shift report** |
| Somebody who spoke up | In a campaign the first person who reports a concern is followed over twelve shifts. Five small slights happen to them. The learner can step in openly, speak to the person alone or do nothing, and sees at the end whether the person is heard, passed over or gone. The texts are drafts that an AI tool wrote, and nobody has reviewed them. The shifts and points are game assumptions, and nothing here is legal advice | Report a concern on the safety page; then the morning page, **People desk** or the person's page |
| An evening at home | Some campaign shifts end with a short scene at one person's home, chosen from what happened: a hard talk, thanks, time away that was refused or approved, exhaustion or overtime. It has no score and changes nothing. The six scenes are drafts that an AI tool wrote, and nobody has reviewed them. If they may come too close to somebody in your group, switch them off first | Under the shift report; **Settings → Evenings at home after a shift** |
| Progress in one skill | A learner's own attempts at different cases of one skill: hazard lessons, case files, one kind of mistake or one daily habit. It shows the share that went well, the number of cases behind each point and its 95% range. Below ten cases it draws no trend. It does not show that the game caused a change, and the cases are not checked to be equally hard | **Learn → My next cases → My progress in one skill** |
| One-page debrief | A printable summary of a shift | The shift report |
| [Debrief board](CLASSROOM.md#start-the-discussion-after-a-shift) | Three moments to talk about, and one line from everybody without names | The shift report, or the end of a timed workshop |
| Class market | Teams run competing firms from a browser on your network | [Classroom guide](CLASSROOM.md) |
| Learning platform package | One case as a SCORM 1.2 package, which sends a score and completion to your platform | [Classroom guide](CLASSROOM.md) |
| Your own sites and cases | Design a floor, or import a scenario file | **Create** |
| Change one rule | One number of a small invented factory, before and after. No score, and nothing goes into the learner record | **Create → Change one rule** |
| Your name and logo | Show your organisation's brand in the game | **Create → Brand pack** |

![The build catalogue with cutting machines, their sizes, needs and prices](media/build-catalogue.png)

## Draft lessons

The lessons below are open in the game so that people can try them and comment. Each one shows its review label.

- **Method modules.** Lessons in which the learner does the work: scores machines, holds a talk with a worker, builds a register, sets a reorder point or works out a net present value. The game marks the entries, explains common mistakes and ends with an unfamiliar case. Topics are mainly maintenance, safety, human performance, lean, inventory, quality and finance. Open **Learn → Method modules**.
- **Hazard lessons.** Short lessons on management decisions, from machine guards and noise to lone work and damaged racking. Each records at least three sources from universities or professional institutes. Open **Learn → Plant hazard lessons**. For a group there are [facilitator guides, a client report and learning platform packages](CLASSROOM.md#hazard-lessons-with-a-group).
- **A lesson for a phone.** Six days for six hours of work: where the time of an order goes in a small sewing workshop. It needs one thumb and no game, and it opens again at the same page. Open `lesson.html` beside the browser game, or send the file `Training/Phone-Lesson.html`. No real phone has been tried, and nobody who runs a small workshop has checked it.
- **Role days.** One day in one job. Open **Learn → Role days** and choose one of [the jobs](ROLE_DAYS.md). Nobody who does these jobs has checked them yet.
- **Safety management.** Ten activities on the running floor, including an emergency drill, a hazard walk and rebuilding an event from its records. Open **Menu → Safety and quality desk → Safety management**.
- **The first minute of an emergency.** A drill on the player's own floor, with the people who are there now. The leader has one minute and 40 words; the clock moves only when they speak or listen. Afterwards the floor is shown from above, second by second, with what each person heard and did. The smoke stands on every tile of the machine and one tile round it, and does not spread. Nobody walks into the smoke: people go round it or take the other door, and who stands in it when the alarm sounds leaves it by the shortest way. The alarm starts at a machine where smoke shuts nobody in. Where there is none, no drill is held, and the page says that the floor has no clear way out and that this comes first. How fast people walk, how far a voice carries and how long people hesitate are assumptions. The texts are drafts that nobody who knows emergencies has checked; what to do at a real site is in its own emergency plan. Open **Menu → Safety and quality desk → Safety management → Emergency drills → Practise the first minute**.
- **The count after an evacuation.** The list is the one written that morning: it misses a lorry driver, still names yesterday's visitor, and cannot say who is in the washroom. The leader chooses where to stand, asks, and names who is still inside. Then the count stands beside who really was, with the gap in the list that caused each mistake. A silent name or an empty lorry cab that was neither reported nor asked about is no good count, also when it turns out well. Three habits of the morning mend the next list. **Emergency drills → Count everybody outside**. A draft; its three public sources are on the page.
- **When is it safe to return?** The alarm is silent and a customer rings. Each machine needs its named checks, and somebody with the authority to restart must say yes: the floor lead or general manager of the running game, or the owner by telephone. A machine can be started too early; the page then shows what the open check would have found and what can follow. The checks are a short example, not a complete list for real machines. **Emergency drills → Decide when it is safe to return**. A draft; its two public sources are on the page.
- **The week after an accident.** An exercise about six people who react in six ways: the one who was hurt, the one who made the mistake, and one who goes quiet. The leader has two hours for six visits of 20 minutes, answers “Can this happen again?” in front of the crew and plans the first ordinary week. A month later the page shows who had no visit and what became of the promise. It is no medical or psychological advice: after a real accident the site follows its own plan. **Emergency drills → Care for people in the week after**. A draft that no adviser has checked; its public source is on the page.
- **The same drill until it holds.** The first minute comes back in the break or at the end of a night shift, with people in other places, one of them away, and one changed detail such as a loud machine. The page sets the drills beside each other in people missed, time and words, counts two good ones in a row and names the weak point to practise next. The hour is played: the shift on the floor does not move. **Emergency drills → Repeat until it holds**. A draft.
- **Energy walk.** Find machines that run for nothing, leaking air and lost heat on a quiet floor, each with its price for a year (example values). Open **Lens → Energy walk**, or **Menu → Safety and quality desk → Environment against cost**.
- **Scrap and its second life.** See what caused your scrap, and try one idea for offcuts, packaging or returned products, with what it brings and costs (example values). Open **Menu → Safety and quality desk → Scrap and its second life**.
- **Deciding on imperfect information.** Parts of the campaign that no report shows, for a talk about what a manager can know. **Menu → Safety and quality desk → Go and see** sends the player to a place while the clock runs; **Routine check of the standards** looks for small lapses that add up over about thirty shifts; **What is changing?** asks the player to name a slow change whose signs are in the ordinary reports. The alert inbox has messages of very different value and a filter by sender. The evening page **What the desk never saw** lists what stayed unseen. Rates, minutes and prices are game assumptions, and no manager has checked them. The Supported difficulty leaves out the lapses and the slow change.
- **Is this message real?** Alert inbox → **Practise: is this message real?** Three invented messages in the owner's name, each better made than the last, then a colleague who reports that they typed a password into a false page. A draft that no person who knows the subject has checked. Nothing of it is saved.
- **Check the suggestion first.** Alert inbox → **Practise: check an automatic suggestion**. Six suggestions of an invented planning program, four good and two confidently wrong, each with the facts it used. The player may look up the missing fact twice. The end counts blind trust (wrong ones followed) and needless doubt (good ones set aside). Draft, not reviewed (#1725).
- **What may be watched.** People desk → Culture → **Practise: agree what may be watched**. An invented case: the crew negotiates what is measured, who sees it and when it is deleted; then the owner asks for a recording, and the end shows what follows when each limit is broken. Draft, not reviewed; it states nothing about any country's law (#1730).

![A lesson on the eight wastes: a worked example, then a table where the learner sorts and ranks what they saw](media/method-lesson.png)

## Planning a session

The [75-minute introductory session](INTRO_SESSION.md) is a complete draft plan for new supervisors. It includes preparation steps, timings, a fallback for a failed computer, debrief questions and record sheets. Nobody has run it yet, so treat the timings as a first guess.

More material:

- [Industry workshops](../Training/Industry-Workshops.md): food packaging, plastics moulding and high-assurance assembly.
- [Transfer session](../Training/Transfer-Session.md): checks whether learners can use the same reasoning on a new case.
- [Trial kit](trial/README.md): a plan, a practical test and the sheets for a small fair trial. [Published trial reports](trial/reports/README.md): none yet.
- [The game beside other ways to learn](COMPARISON.md), with the case for using something else.

For facilitator tools such as scoring and teaching notes, turn on **Settings → Trainer controls**. Turn it off on learners' machines while they play.

## How learners are assessed

The game keeps two results apart, because a good decision can still have a poor outcome:

- **Game outcome:** what happened in the simulation, such as orders delivered on time. Luck can affect it.
- **Process score:** how the learner reasoned. You rate nine criteria from 0 to 2, using evidence you saw.

Each learner's record stays on their own computer until they export it. You can import those records into a cohort view, one at a time or [a whole folder at once](CLASSROOM.md#collect-the-results-of-a-large-class), compare team results and print completion records. The game can also print a certificate at a pass level. That page is provisional. It records practice and is not an accreditation, and its [pass marks](PASS_MARKS.md) are drafts.

## Privacy and hosting

There are no accounts, no analytics and no project server. If you host the browser edition, a class market or learner saves, you run them on your own computers and you are responsible for the data. Read [self-hosting](SELF_HOSTING.md) and [privacy](PRIVACY.md) first.

## Language

English and Spanish. The Spanish has not yet been verified by a native speaker. Ten method modules keep to a [level for plain language](METHOD_MODULES.md#plain-language) and explain their hard words in the case. The conversations follow one way of talking at work; [people from a region can write their own version](../Training/Local-Version.md).

## What is planned

- A published download ([#48](https://github.com/02perstack/under-new-management/issues/48)). A [development preview for browsers](https://02perstack.github.io/under-new-management/) is already public ([#46](https://github.com/02perstack/under-new-management/issues/46)).
- A first session run by an instructor who did not build the game ([#436](https://github.com/02perstack/under-new-management/issues/436)).
- Assessing a cohort across a whole programme ([#102](https://github.com/02perstack/under-new-management/issues/102)).
- Checks by qualified people of the [safety lessons](https://github.com/02perstack/under-new-management/issues/1411), [role days](https://github.com/02perstack/under-new-management/issues/1412) and [method lessons](https://github.com/02perstack/under-new-management/issues/1413).

The [roadmap](ROADMAP.md) has the wider picture. To offer a trial, a review or a correction, [open an issue](https://github.com/02perstack/under-new-management/issues/new/choose). Issues are public, so leave out names and employer details.
