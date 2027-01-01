# Review policy

**For trainers, subject experts and lesson authors.** What the labels "draft", "not reviewed" and "reviewed" mean in this project, and who may apply them.

**Today no lesson has been reviewed by a qualified person.** If you could review one, please comment on the list that fits you: [safety lessons (#1411)](https://github.com/02perstack/under-new-management/issues/1411), [role days (#1412)](https://github.com/02perstack/under-new-management/issues/1412) or [method lessons (#1413)](https://github.com/02perstack/under-new-management/issues/1413).

Status: approved by the project owner on 16 December 2026; the rule on closing issues changed on 23 December 2026. Where `docs/METHOD_MODULES.md` or
`docs/planning/college-level-standard.md` disagree with this policy, this policy applies.

## Principle

Every player-facing claim is labelled with what has actually been checked, and by whom.
We never label something "reviewed" unless a named person reviewed it, with a date.
This policy changes *when* expert review happens, not whether the label is honest.

## Tiers

| Tier | What it covers | Before release | After release |
|---|---|---|---|
| 1. Mechanics, balance, UI | Simulation rules, numbers, screens, scoring | Automated tests, harness verify, owner play-through | Tuning from player data |
| 2. Legal and safety content | Statements of law, regulation, standards, safety rules | Research against three trusted primary sources, cited; owner sign-off | Named qualified reviewer, with date |
| 3. Other languages | Any text outside English and Spanish | Machine translation labelled "not reviewed" in the game | Native speaker and subject expert review |
| English and Spanish | All player-facing text in these two | Owner verification (owner is the reviewer for these) | Optional further review |

## Rules for tier 2 (legal and safety)

1. Use three sources from a university or a recognised professional institute (for example a university law or safety department, or a chartered safety body). Law text and regulator guidance may be cited alongside them. Record each in the module's `sources` with a jurisdiction, a type and a checked date.
2. Where the three disagree, the module states the disagreement and does not pick one silently.
3. The in-game label reads "Research-based, not reviewed by a qualified person" until the named review is recorded.
4. Tier 2 modules ship before review, labelled and cited as above. They must not be used as a qualification or certificate.

## Rules for tier 3 (other languages)

1. Text ships in the game only when it is labelled "machine translated, not reviewed".
2. The language is not presented as complete until a native speaker reviews it.

## How a review is done and recorded

1. **Make the page.** `python -m harness review page role_day/estimator hazard/hot-work` writes one web page a lesson into `harness/runtime/review`. `role_day`, `hazard` or `module` alone means every lesson of that kind. The page holds every text a player can meet, in English and Spanish side by side, each with a number and an empty place for a correction. It works without the game, without a network and on paper.
2. **The reviewer fills it in** and saves it: corrections beside the lines, then name, job, date and a verdict. The page sends nothing. Tell the reviewer first that name, job, date and verdict become public when they are recorded.
3. **Read what came back.** `python -m harness review changes FILE` lists each correction beside the text as it is now, and marks a line whose text changed after the page was made. It changes nothing. Somebody decides about each line and edits the lesson.
4. **Record the verdict.** The same command prints the record. Whoever knows that this person really sent it adds the record to `game/data/reviews.json`, the only place where a review is recorded. The game then names the reviewer, the job and the date on the lesson.

| Verdict | What it means |
|---|---|
| `approved` | Fit to teach as it stands. Only this one takes the "not reviewed" label off |
| `corrections` | Fit only after the corrections. The label stays; the reviewer reads the corrected lesson again |
| `rejected` | Not fit to teach. The label stays |

A review holds for the text that was read. When anything in the lesson changes, the label comes back by itself, and `python -m harness review status` lists the review as lapsed. The newest record counts. `python -m harness trace` refuses a record without a name, a job and a real date, and a lesson that calls itself reviewed without such a record.

### A lesson that rests on law

Law differs from place to place, so every hazard lesson, and every method lesson that cites a law, has a `place`: `generic`, or one profile of `game/sim/safety_basis.gd`. A place the game does not know is refused by `SafetyBasis.valid()` and by the check of a method lesson.

- **A signature is for one place.** The reviewer chooses the place on the page. Each place has a state of its own: a lesson can be signed in New South Wales and a draft in the United States.
- **A signature ends** when the lesson changes, or when the law behind the place changes (raise `version` of the profile).
- **Another version for one place** goes into `places` of the lesson: only the fields that differ, for example `"places": {"nsw": {"situation": {...}}}`. The command then makes one page for each version.
- **Without a version for the learner's place** the game shows the general one and says so. It never shows the law of another country in its place. The learner says where he or she works under Settings.

### Only reviewed lessons

A group that may only see signed hazard lessons sets "Hazard lessons: only reviewed ones" under Settings. Lessons without a signature are then closed, and the list says how many and why. No hazard lesson is signed today, so this setting closes all of them.

An AI tool may make pages, list corrections and find errors. It never writes a verdict and never adds a record on its own.

## How real is a figure?

Each technical figure or rule in a lesson has one of three labels ([#1527](https://github.com/02perstack/under-new-management/issues/1527)). The label stands beside the figure on the page, as a sign and a word. **The owner has not confirmed this wording yet.**

| Label | What it promises the learner | Example |
|---|---|---|
| `= real` | The source named on the page was read on the date given there, and it says this. It can still have changed, or not apply where you work | Above about 35 degrees Celsius, moving more air stops helping (University of Connecticut, read on 21 December 2026) |
| `≈ simplified` | It is modelled on real work, but shortened or rounded so that the game can play it. Do not use the number at work | A week of trying gloves is played as 25 minutes |
| `* invented` | Made up for the story. It says nothing about real work | The forecast is 36 degrees for the week |

- A value called real needs a source of the same lesson and the date it was read. The game and the tests refuse it otherwise.
- The label says where a figure comes from. It does not say that a qualified person approved it: "not reviewed" stays.
- In a lesson file: `"figures": [{"text": {"en": "...", "es": "..."}, "kind": "real", "source": "<url of one of its sources>"}]`. The text must stand in the lesson word for word.
- Every hazard lesson has labels. `tests/plant_hazard_cases_tests.gd` fails when a measure has none. Of the method lessons, only US9 (overtime pay) has them; the others say that nobody has labelled their figures yet.

## When a learner doubts an answer

The result page of a role day and of a hazard lesson has the link **Challenge this answer**. It shows a text with the lesson, its version and the chosen answer, and then opens a public form in the browser. The game adds no name and keeps nothing.

Somebody who knows the work decides, and writes the reason in the issue. The decision then goes into the lesson, with the day and the issue number but without a person's name:

`"challenges": [{"date": "2027-01-31", "issue": 123, "decision": {"en": "...", "es": "..."}}]`

The next learner reads the newest decision on the result page. `python -m harness trace` refuses a decision without a date, an issue or one of the two languages. A decision is not a review, and it does not take the "not reviewed" label off. No decision exists yet.

## What does not change

- A lesson is called reviewed only with a real reviewer's name and date. In a method module `review.state` may stay `draft`: the record is enough.
- An open issue means work to do. When a lesson, a role day or a hazard case is built and only an outside review is left, its issue closes and the review moves to [#1411](https://github.com/02perstack/under-new-management/issues/1411), [#1412](https://github.com/02perstack/under-new-management/issues/1412) or [#1413](https://github.com/02perstack/under-new-management/issues/1413). The closing note says it was built, not reviewed. An item is ticked there only with a real reviewer's name and date.
- An issue with a criterion that is not met stays open, unless the owner postpones it. Postponed work is closed as not planned and listed in [#1414](https://github.com/02perstack/under-new-management/issues/1414). It reopens when work on it starts. A draft alone reopens nothing.
- Releases stay with the owner.
- Every change still goes through the merge gate, and central files stay single-writer.

## Decisions

1. **Sources (decided):** university or recognised professional institute level, as in rule 1 above.
2. **Shipping (decided):** tier 2 content ships before review, labelled and cited.
3. **Issues (decided 23 December 2026):** outside reviews are tracked in three lists, not in one open issue per lesson.
4. **Reviewers (open):** not yet named. Until a reviewer is recorded, the label stays on.
