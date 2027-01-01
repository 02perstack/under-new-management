# Trial kit: does the game teach anything?

**For a programme owner who wants a fair answer before giving the game to more people.** The plan, the materials and the sheets for one small trial in which one group plays and a similar group waits.

**Draft. No trial has been run, and nobody outside the project has read this plan.** It is not ethical or legal advice. If your organisation has rules for research with people, follow those first.

| File | Use |
|---|---|
| [statement.md](statement.md) | One page to fill in and date **before** anybody plays: the skill, the number, the riskiest assumption and the stop date |
| [consent.md](consent.md) | What each person is told, and how they leave |
| [practical-test.md](practical-test.md) | The test, in two versions, with the marking key |
| [results.csv](results.csv) | The empty results sheet, with codes and no names |
| [results-invented.csv](results-invented.csv) | The same sheet filled with **invented** figures and one more column that says so |
| [report.md](report.md) | The report to publish, whatever the result is |
| [first-ten-minutes.md](first-ten-minutes.md) | A sheet for watching where a newcomer gives up |
| [printed-sheet.md](printed-sheet.md) | Ten minutes to find out whether a printed floor plan explains itself |
| [unfinished-work.md](unfinished-work.md) | How to show one unfinished part to a few outsiders, with a draft invitation and an empty record |
| [first-change.md](first-change.md) | A sheet for watching somebody make their first change to the project |

**Copy a sheet somewhere private before you fill it in. Never commit a filled sheet:** this repository is public.

## The plan

1. **One skill.** The first trial tests one skill: finding what limits the work, and choosing one change with its cost. The shifts in the [75-minute session](../INTRO_SESSION.md) practise it.
2. **Who.** Adults who are new to supervising or to operations, have not played the game and agree to take part. Write down how you found them. Do not use the test to choose, promote or grade anybody.
3. **Statement.** Fill in the [statement](statement.md) and date it. Publish it, or send it to somebody outside the project, before the first test.
4. **First test.** Everybody takes the [practical test](practical-test.md). Half get version A and half version B, by the toss of a coin.
5. **Two groups by chance.** After the first test, put the codes in a random order. The first half plays and the second half waits. Do not let people choose, and do not split by shift, team or class: a whole team in one group counts as little more than one person.
6. **Playing.** The first group takes the 75-minute session and may play as much as they like for two weeks. Note the minutes. The waiting group does its normal work and gets no other course on the subject.
7. **Second test.** In the week after, everybody takes the other version. The marker does not know who played.
8. **Follow-up.** Six weeks later, everybody who can be reached works on [a case they have not seen](#the-follow-up-case).
9. **The waiting group plays.** Now they get the same session. Nobody is left out for the sake of the trial.
10. **Report.** Fill in the [report](report.md) and publish it, whatever it says.

## How many people

These numbers are for two equal groups, an 80% chance to notice a real difference, and a 5% chance to see one that is not there. The size of a difference is given in standard deviations of the test score.

| Difference you want to notice | People in each group |
|---|---|
| Large (0.8) | 25 |
| Medium (0.5) | 63 |
| Small (0.3) | 175 |

If the scores on the 8-point test spread by about 2 points, a medium difference is 1 point. Invite a quarter more people than you need, because some will leave.

**With 12 people in each group you can only notice a very large difference (more than 1.1).** Such a trial is still useful: it shows whether the test, the timing and the instructions work, how many people leave and why. It cannot show that the game works, and it cannot show that it does not. Say so in the report.

## The follow-up case

The follow-up should measure the skill and not the memory of a case. Choose a case the learner has not opened. The learner's **Completion record** lists every case and lesson they finished with its date, and the cases they opened and did not finish. A case opened in an older version of the game, or on another computer, is not on that list, so ask as well.

| Skill | Practised in | Follow-up case | If they have seen it |
|---|---|---|---|
| Find what limits the work | Three shifts: find what limits the work | The wrong bottleneck | The practical test, in the version they had first |
| Act on missing material | The late kit | The short delivery | The revised ETA |

An instructor should agree the choice before the trial starts; nobody has yet. The learner plays the case without help. With **Trainer controls** on, open **Score this run** on the shift report, score the nine criteria, mark the attempt as **independent transfer** if nobody helped, and use **Follow-up attempt** to write the day and what it checks. **Train others → Cohort and course view → Follow-up some weeks later** then shows how many were invited, came back, stopped or stayed away, beside the mean. It also shows:

- the score before and at the follow-up, for the same people
- each of the nine criteria before and at the follow-up, with what faded most first
- how many had met the follow-up case before, because their scores may show memory

Scores are shown only when they come from at least 10 learners, and no two figures on one page give away so few. Two pages together, such as this one and **Results by group**, can still give one person away, so do not publish both. With fewer, the page shows how many people came back and nothing else.

The page gives means without a range. Even with 10 people, a change of a few points can be chance.

Never count a missing person as zero, and never leave them out in silence. The people who come back are often the ones who liked it.

You may also ask each learner to estimate what one problem at their work costs in a year, before the course and at the follow-up. An estimate is an opinion and not a measurement. Do not write down which employer or which problem it was.

## The results sheet

One row for each person, also for those who left. The list that links codes to people stays in a separate private file, away from the results, and is deleted when the follow-up is over.

| Column | What goes in |
|---|---|
| `code` | A code such as P01. No name, no initials |
| `group` | `play` or `wait` |
| `before_version`, `before_score`, `before_date` | A or B, 0 to 8, and the day |
| `minutes_played` | From the session and the learner's own note |
| `after_version`, `after_score`, `after_date` | The other version |
| `follow_up_case`, `follow_up_score`, `follow_up_date` | The case, the assessed score from 0 to 100, and the day |
| `cost_estimate_before`, `cost_estimate_after` | Optional, a whole amount a year |
| `left_early`, `reason_left` | `yes` or `no`, and the reason in their words, without names |

A field that was not reached stays **empty**. Empty is not zero.

### Working out the result

For each person take the change: the second score minus the first. Compare the mean change of the two groups. In a spreadsheet, with the changes of the group that played in `A` and of the group that waited in `B`:

- Difference: `=AVERAGE(A)-AVERAGE(B)`
- Margin: `=T.INV.2T(0.05,MIN(COUNT(A),COUNT(B))-1)*SQRT(VAR.S(A)/COUNT(A)+VAR.S(B)/COUNT(B))`
- The range that fits the data runs from the difference minus the margin to the difference plus the margin. If zero lies inside it, you cannot say which group did better.

The invented sheet gives a difference of 0.64 points, and a range from -0.38 to 1.66. Use it to check your formulas.

## Questions about the learners

A programme owner may want to know whether the lessons work as well for everybody. The learner record has two optional questions and no more. Each is there because a decision depends on it.

| Question | The decision that depends on it |
|---|---|
| First language, in the learner's own words | Whether the texts need plainer words or another language before the next course |
| Years in this kind of job | Whether beginners and experienced people need different first cases |

Gender, age, health, origin and employer are left out: this kit has no decision that depends on them. If your programme has one, ask on your own form, with its own consent, and keep it out of the game.

**Results by group** in the cohort view shows no group of fewer than 10 learners, and hides a second group when the first could be worked out from the total. In 2010, 39 of the 51 US state school systems (the states and Washington DC) used 10 as their smallest group, and 7 used 5 ([NCES 2011-603](https://nces.ed.gov/pubs2011/2011603.pdf), read on 28 December 2026). Ten is a common rule and not a guarantee. Two views of a class taken before and after one person joins can still give that person away, so do not publish both.

## Five assumptions that could sink the project

The first trial should test the riskiest one. These are the project's own guesses, to be corrected by whoever runs the trial.

1. People who play decide better in a place the game does not show.
2. What they learned is still there six weeks later.
3. Newcomers get past the first ten minutes without help.
4. A trainer who did not build the game can run the session.
5. Playing does not make beginners surer than they should be.
