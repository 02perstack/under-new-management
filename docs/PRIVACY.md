# Privacy

**For players, instructors and training providers.** What the game stores, where, and what can leave your computer.

This page describes what the code on `main` does. It is not legal advice, and no privacy professional has reviewed it.

## Short version

- The game has no accounts, no analytics and no telemetry. It does not send data to the project or to anyone else.
- It stores files on your own computer (or in your browser's storage for the web build).
- Four optional features can move data to other people: the learning platform package, the class market, the class save host and playing together on your own network. All are off unless someone sets them up, and all are described below.

## What the game stores locally

On Windows these live in Godot's user data folder (`user://`). In the browser they live in that web address's browser storage. The page around the game also keeps there the download size you agreed to, a copy of the game files so that the game opens without a connection, and for the phone lesson your page, your answers and the language. Nothing of this is sent anywhere, and clearing the site's data removes it.

| What | File or place |
|---|---|
| Saves, autosave and backup, each with the decisions you made in the shift and what the floor showed then | `user://save_*`, `user://autosave`, first-shift saves |
| Settings (language, text size, floor text, reduced motion, key bindings), your best result in each role day, and the choices and date of your last try of a day whose result arrives later | `user://shell_settings.cfg`, `user://view_settings.cfg` |
| Progress, stars, challenge rankings | `user://campaign_progress.cfg`, `casual_progress.cfg`, `scenario_stars.cfg`, `seeded-challenge-rankings-v1.json` |
| Learner record: a random id, the display name you type, your answers about your first language and your years in the job if you choose to give them, attempts, scores and reflections, the time of the last change, the first and the last day you opened each case, each lesson you finish with its date and result (a role day also says whether it was practice or assessed, and a day that hides something says whether you noticed it), each answer you give in a hazard lesson, and the kinds of mistake behind your answers in a case file | `user://learner_record.json` |
| Practice journal: the notes you write beside a lesson or case, your own explanation, your own answer at a decision of a role day, how sure you were and what you expected after a role day or dilemma, the day you last practised each lesson scenario, and which parts your first try was right on that day and the practice day before it, the habit you chose for the daily situations, the day of your first and latest answer to each one and what you chose, how far you are with the bench that is improved ten times, and the decisions of a shift at which you marked a missed clue or wrote your reason, and the rules you wrote for yourself with whether you kept them, and the methods you wrote for others with the words of those who followed them, and the pages of intent you wrote before a shift (the save holds only the choices and the amount), and the action you agreed with your manager, with its date and the name or role of the person who will ask, and each measure you record before and after a change with its dates and what you said kept or lost the gain. No save, report, export, problem report or learning platform result contains it. Only the page you save yourself for your manager holds the action, its date, that person and the lesson, and the page you save for an employer can hold a reason you wrote at a decision | `user://practice_journal.json` |
| Where you stopped in your last eight unfinished lessons, cases, role days and dilemmas, with the answers you gave in them. Finishing one removes it. **New learner on this computer** puts the file aside under a code made from that learner's id | `user://lesson_place.save`, `user://lesson_place_*.save` and their backups |
| Instructor cohort: learner records you drop in, and the records of earlier learners on this computer (**New learner on this computer** moves the last record here) | `user://cohort/` |
| Team results you import to compare a class | `user://class_results` |
| Races between two crews: the name you type for your crew and the finished day, also the file you bring in from the other crew. **Delete the results of this race** removes them | `user://crew_races` |
| Challenge of the week: one file for each week you began, with your open attempt or your finished day. The open attempt is a save like the others, so it holds the name you typed for your saves. The day of another player that you bring in is not stored. Delete a file to remove it | `user://weekly_challenges` |
| Results of timed workshops | `user://workshop-result-*` |
| The lines people write on the debrief board ("One line from everybody") | Not stored. They stay in memory until you delete them, start another workshop or close the game |
| Places you keep in the gallery: a picture, the name you type, the date, the results of that moment and the plan of the floor with the names of the crew. At most 24; **Delete** in the gallery removes one | `user://gallery` |
| Photos you take in the game, and plan pictures you place under a floor | `user://photos`, `user://underlays` |
| The moments of role days that you ticked as ones you liked, by role and number, with the settings. No save, report or export holds them | `user://shell_settings.cfg` |
| The tests you design yourself for a Ghost experiment: your question, what you expected, what you measured and the result, for the last 100 tests. No save or learner record contains them; a report or trial file that you export contains the test it belongs to. You can delete each test under My earlier tests | `user://test_log.json` |
| Plans of the site designer that gave way to another one, with the names of the crew in them; **New plan** lists them and **Delete** there removes one. Also the plan that is open there, and its text as you typed it while it cannot be read | `user://earlier_plans`, `user://site_designer_plan.json`, `user://site_designer_plan.json.typed.txt` |
| The layout challenge you opened last, and the one before it: the hall, the orders, the names of the crew and the layout to beat, and no results. A challenge travels only as a file that you save and pass on yourself; the name you gave the plan is not in it, the names of the crew and of the orders are. Delete the file to remove it | `user://layout_challenge.json`, `user://layout_challenge.json.previous` |
| Your own plans, blueprints, Ghost experiments, trial setups and variants, brand and translation packs | `user://factory_blueprints.json`, `ghost_experiments`, `ghost_trial_setups.cfg`, `ghost_variants`, `brand.json`, `translations`, `content-packs.json` |
| The moment you mark under "Try a different decision", with what you wrote there, and observations you enter for the calibration report | `user://decision_moment.json`, `user://calibration.json` |
| Market against computer rivals: the saved market, its backup and a copy from the start of each quarter | `user://market` |
| Container terminal: the shift you have not finished, and a file that could not be read | `user://terminal` |
| Class market session (instructor only) | `user://market_session` |
| A factory you share with other players: the save and their codes (the host only) | `user://shared_factory` (older ones: `shared_factory-*`) |
| Class save host: learner codes and each learner's latest save (provider only) | the host's `folder`, default `user://class_saves` |
| The last comparison report you exported | `user://factory_comparison.html`, `.json` and `.csv` |
| Log | `user://logs/godot.log` |

The learner record is a private local file. It keeps a random id and the name you type. It does not match records by name, and it is not a certificate. Delete the files, or clear site data in the browser, to remove everything.

## What leaves your computer, and only when you choose

- **Exports and downloads:** reports, CSV, HTML, portable saves and learner records are written to files you choose. A portable save holds the day and time you started the shift, the factory, orders, money, crew and any names you typed. Share them with care.
- **Something stops me from playing (Settings):** a text that you fill in and copy yourself, never sent. The game adds its version, the kind of system, the window size, the language, the text sizes, the motion and the grid contrast, and nothing of the save.
- **Your page for an employer:** only if you save it on the career page. It holds the parts of one decision as they stand in the boxes, which can include your reason from the practice journal, and a line that it is practice and not proof of skill. The game keeps nothing you type there and sends nothing.
- **A case from your own work (role days):** the ten answers stay in memory until you close the game, and only the file that you save yourself holds them. The game first lists words that look like names and asks you to change them or to say that they are invented; it can miss names. Neither the learner record nor a save holds the case. What a player writes before seeing its answers goes into the practice journal, like every own answer.
- **Problem report:** saved to a file and never sent (the game says "Nothing was sent"). It holds the build version, whether the save loads, the full save and the last 200 log lines with your home folder name removed. Read it before you send it to anyone.
- **SCORM package:** when a case runs inside a learning platform, the page sends the platform the score and whether the case was completed (`cmi.core.score.*`, `cmi.core.lesson_status`; `harness/scorm_bridge.js`). It sends pass or fail only if whoever built the package asked for that. The platform decides what else it records about the learner. The game sends no name.
- **Study file:** only when you press **Take part in a study (optional)** on your learner record, and only after you have read everything in it. You choose where the file goes, and nothing is sent. [What it holds](#the-study-file) is listed below. You can use the whole game without it.
- **Class market:** only if an instructor starts the host. Students open a page in a browser on the instructor's network. Team decisions go to the host over plain HTTP, so anyone on that network could read them and the join codes. No student names are asked for. What teams type (aims, guesses) is kept in the session folder and shown to the class. It holds a copy of the market from the start of every round, too, so that a round can be played again. That folder also holds the join codes, so treat it like a password list. See [CLASSROOM.md](CLASSROOM.md).
- **Challenge this answer:** only if you choose it on a result page. Your browser opens a public form on GitHub with the lesson, its version and the answers you chose. The game first shows you this text. It adds no name and nothing from your learner record, and it sends and keeps nothing itself.
- **Playing together:** only after you press Start on its page. The other players open a page in a browser on your network and see the factory, the names of its made-up crew and which player did what, by number. No names of players are asked for or stored. Plain HTTP, so anyone on that network could read the codes. See [PLAY_TOGETHER.md](PLAY_TOGETHER.md).
- **Class save host:** only if a training provider starts it. A learner uploads a portable save with a learner code; it is kept in the host's folder until the provider deletes it. Codes only, no names. Plain HTTP unless the provider puts HTTPS in front. See [SELF_HOSTING.md](SELF_HOSTING.md).

## The study file

A study may ask volunteers for this file. It holds the shortest list that answers the questions of a study, and each measure is a count that the game works out from your learner record when you open the page.

| In the file | The question it answers |
|---|---|
| Version of the game | Which version do the answers belong to? |
| Days on which you finished something | Do people come back? |
| Whole weeks between the first and the last of those days | For how long do they keep playing? |
| Shifts and cases finished | What do people use? |
| Lessons finished | What do people use? |
| Hazard lessons answered | What do people use? |

Left out, because each could point to a person: your name, the random id, dates, your answers about yourself, scores, and everything you typed.

The person who runs the study keeps the files outside this repository and deletes them within 12 months of receiving them, or sooner if the study ends. The file carries no code, so a file that was handed over without one cannot be found again to delete it: ask for a participant code if you may want to withdraw ([trial consent note](trial/consent.md)).

## Results by group

A trainer who has learners' exported records can see mean scores by first language or by years in the job, if the learners answered those questions. The game never shows a group of fewer than 10 learners, and it hides a second group when the first could be worked out from the total. The trainer still holds the records themselves and can read the answers in them.

## Gaps

- No independent privacy review has been done.
- The web build is hosted by the training provider who serves it ([#1014](https://github.com/02perstack/under-new-management/issues/1014)). The project runs no hosted service, and the game does not control what the provider's server logs.
- Whether learner records or SCORM results are personal data in your country, and what you must tell learners, is for the course owner to decide.
