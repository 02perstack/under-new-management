# Review policy

**For trainers, subject experts and lesson authors.** What the labels "draft", "not reviewed" and "reviewed" mean in this project, and who may apply them.

**Today no lesson has been reviewed by a qualified person.** If you could review one, please [open an issue](https://github.com/02perstack/under-new-management/issues/new/choose) and say what you are qualified to check.

Status: approved by the project owner on 16 December 2026. Where `docs/METHOD_MODULES.md` or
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

## What does not change

- The `review.state` field is set to `reviewed` only with a real reviewer's name and date.
- No issue is closed by hand as done. Human-gated issues stay open until the named person signs off.
- One exception: a method nobody has started may be closed as not planned and listed in its epic's method catalogue. It reopens and links back to the epic when work on it starts.
- Releases stay with the owner.
- Every change still goes through the merge gate, and central files stay single-writer.

## Decisions

1. **Sources (decided):** university or recognised professional institute level, as in rule 1 above.
2. **Shipping (decided):** tier 2 content ships before review, labelled and cited.
3. **Reviewers (open):** not yet named. Until a reviewer is recorded, the label stays on.
