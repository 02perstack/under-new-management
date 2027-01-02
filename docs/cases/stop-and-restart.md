# Case: stop a machine, and start it safely again

**For an employer who wants to follow one paper process into software.** The paper side is a common way of working, described in general. It was not recorded at a real company, and no time was measured.

> A generic exercise. It is not based on the law of any country, no qualified person has reviewed it, and it is not legal advice. Do not use it as the procedure of a real workplace.

## Before, on paper

```mermaid
flowchart TD
  A[A worker sees a loose guard] --> B[Writes a card and looks for the supervisor]
  B --> C{Is the supervisor there?}
  C -- no --> D[The card lies on a desk]
  C -- yes --> E[A tag goes on the machine]
  E --> F[Somebody repairs it and signs]
  F --> G[The machine runs]
  G --> H[The card goes into a folder]
```

Where paper lets go: the card can wait on a desk, the machine can start before all signatures are there, and nobody has to look again on the next day.

## After, in the game

```mermaid
flowchart TD
  A[A worker reports a hazard and may stop that one machine] --> B{Does somebody own it within 10 minutes?}
  B -- no --> C[It goes to the floor lead, the general manager, then the owner]
  C --> B
  B -- yes --> D[An owner and a check are named]
  D --> E[What was done, and the result of the check, are written down]
  E --> F{Does a named person approve the restart?}
  F -- not yet --> E
  F -- yes --> G[The machine runs]
  G --> H{Next shift: did it hold?}
  H -- yes --> I[Closed, and kept on record]
  H -- no --> J[The machine stops again, and the owner must approve the next restart]
  J --> E
```

In the game: **Safety and quality desk**. The rules are in [`safety_incidents.gd`](../../game/sim/safety_incidents.gd).

| Question | Answer |
| --- | --- |
| What is stored? | Who reported, the machine, the hazard, a note, the minute and whether work stopped. Then the owner, the check, the action, its result, who approved the restart, and each attempt that failed |
| Who may report and stop? | Any worker on the crew, for that one machine. The rest of the floor goes on |
| Who may approve the restart? | The floor lead, the general manager or the business lead, by name. If nobody is named, nobody at work may. After a failed repair the owner has to agree first |
| What cannot be skipped? | The machine stays stopped while the owner of the report, the action or the result of the check is missing. The result is checked again on the next shift, not on the same one |
| What does it cost the reporter? | Nothing: no pay, no morale, no score |

## How it is checked

- The process itself: [`site_operations_editor_tests.gd`](../../tests/site_operations_editor_tests.gd), requirement ACC-274 in [`requirements.json`](../../harness/requirements.json).
- Who may approve: [`operations_desk_tests.gd`](../../tests/operations_desk_tests.gd), requirement ACC-6810. Until 2 January 2027 any worker could approve a restart where no lead was named. The owner then decided that it needs a named person.
- Damaged or edited saves with an impossible report are refused: `valid_reports` in the same file as the rules.

These tests show that the game keeps to its own rules. They do not show that the rules are right for a real workplace.

## Built, and not built

| Step | State |
| --- | --- |
| Report, stop, pass on, investigate, correct, approve, check on the next shift | Built |
| The same process as practice: a [drill for a safe return](../../tests/safe_return_tests.gd) | Built, as a draft |
| A check by a qualified safety person | Planned: [#1411](https://github.com/02perstack/under-new-management/issues/1411) |
| A link to the real machines or systems of a company | Not planned |
