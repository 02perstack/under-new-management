# Results by kind of task and model (#2166)

For a delivery lead who wants to pick a model from what happened before.

**No case is recorded yet, so this page supports no choice.** [task-register.csv](task-register.csv) holds its header only.

## Four kinds of task

Give each task one kind, by what it had to deliver. When two fit, take the first in this list.

| Kind | The task was to | Accepted when |
|---|---|---|
| `repair` | remove a fault that had been found | a test that failed because of the fault passes, and the change is merged |
| `build` | make something new work in the game or its tools | the criteria written before the work are met, its checks pass, and the change is merged |
| `write` | write or translate text: lessons, documents, messages | someone who did not write it accepts it, and the change is merged |
| `review` | look for faults in someone else's work, changing nothing | each reported fault was checked; the reviewer is accepted when what it reported is real |

Passing checks and a merge are not an independent review. Say in `note` who or what accepted the work.

## Record a finished task

One row for each task that ended, whether it worked or not. Leave out tasks still open.

| Column | What to write |
|---|---|
| `task_ref` | issue or pull request number |
| `kind` | `build`, `repair`, `write` or `review` |
| `model` | the name and version of the model that did the work; `unknown` if not known. A task shared by models gets `mixed` |
| `result` | `accepted`, `rejected` or `abandoned` |
| `repeats` | times the work was sent back or started again; empty when unknown |
| `minutes` | time from start to end, people's and machine's together; empty when unknown, never guessed |
| `evidence_reference` | pull request, check run or review that shows the result |
| `note` | who accepted it, and anything that makes the case unlike others |

Keep a private copy and fill that in. Then:

```
python -m harness.task_results PATH_TO_YOUR_COPY.csv
```

Each line gives the number of cases. Below five cases of one kind and model it says `too few to compare` and shows no share. Five is a chosen floor, not a statistical test. Tasks were not given to models by chance, so a difference may come from which tasks each model got. [The matched pilot](PILOT.md) is the place to compare on the same tasks.

## Why the history is not used to fill the register

The commits of this repository name models, and pull requests have opening and merge times. Neither says which task a commit ended, how often work was sent back, what was thrown away or how long the work took. A pull request holds many tasks by several models, and failed attempts mostly never reach the repository. Counting commits would favour whichever model wrote the most of them.
