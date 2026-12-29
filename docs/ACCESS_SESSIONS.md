# Sessions with disabled players

**For whoever invites the players.** A plan to find the places where the game stops somebody: who to invite, what everybody tries, what is written down and what happens with it.

**Draft. No session has been held** ([#1690](https://github.com/02perstack/under-new-management/issues/1690)). Nobody who is disabled and no accessibility specialist has read this plan. Ask the first person you invite what is wrong with it.

## Before you invite anybody

- **Somebody has to decide:** who runs the sessions, how many there are, and how people are thanked. Offer the same thanks to everybody, say it in the invitation, and give it also to a person who stops after five minutes. Paid time is the normal way to ask an expert for work, and that is what this is.
- **Use their own equipment.** People come with their own computer, settings and helper programs, at a place and time of their choice. A strange computer tests the computer, not the game.
- **Say what is not known.** No screen reader, switch, head pointer, magnifier or voice control has been tried with the game. The picture has not been measured for flashes. Tell this to everybody before the first screen, because a person with photosensitive epilepsy or migraine needs it to decide.
- **Send the text first.** The three tasks and the questions below go to the person at least two days before.
- Read the [open barriers](ACCESSIBILITY.md#known-barriers) and take the newest version, the same one for everybody.

## Who to invite

At least one person for each row, and two where you can. One person can fit several rows. The rows say how somebody plays. They do not ask for a diagnosis, and you should not ask for one either.

| How somebody plays | Equipment they may bring | What we know least about |
|---|---|---|
| Listens instead of looking | screen reader | whether the floor can be understood at all |
| Sees part of the screen, or needs it large | magnifier, large text, high contrast | desks and tables at the largest text |
| Sees colours differently | none, or a colour filter | the [signs beside the colours](ACCESSIBILITY.md#colour-is-never-alone) |
| Does not hear, or hears little | none, or captions | whether every sound also shows |
| Uses no mouse | keyboard, switch, sticky keys | desks outside the first shift |
| Uses a pointer with little precision, or one hand | trackball, head or eye pointer, large mouse | small marks on the floor |
| Speaks to the computer | voice control | names of buttons that are only a picture |
| Reads slowly, or loses the thread | reading aids, a quiet room | long texts and several notices at once |
| Gets ill from motion or flicker, or tires quickly | reduced motion, breaks | motion on the floor |

## What everybody tries

The same three tasks in the same order, so that the results can be compared. At most 60 minutes with a break after 25. The person may stop, skip or change the order at any time.

1. **Make it fit you.** Open **Settings → Display and accessibility** from the title, and set the text, the motion and the sound the way you want them.
2. **Guided First Shift**, from the title to the end of the shift report. It is the first lesson of every player.
3. **Leave and come back.** Save, close the game, open it and press **Continue**.

If somebody is stopped, wait one minute, then ask: "What would you do now if I were not here?" Then help them past it, and write down that you helped. Do not explain the game in advance.

After each task ask: *What stopped you or slowed you down? How did you get past it? Would you have gone on without me?*

## What is written down

Write one line for each barrier, and nothing else.

| Write down | Do not write down |
|---|---|
| The place in the game, as its title says it | Name, age, contact, employer |
| What the person wanted to do there | Diagnosis, or why somebody plays this way |
| The equipment and its version, such as "NVDA, its version, keyboard only" | Which barriers belong to the same person |
| What happened | A recording of the screen, voice or face |
| How they got past it, or that they did not | How good or fast somebody was |

Rare equipment can point to a person in a small group. Then write only its kind, such as "switch". Contact details for the invitation and the thanks stay with whoever runs the sessions, apart from the lines, and are deleted when the thanks have been given.

| Place in the game | Wanted to | Equipment | What happened | Way past it | Stops, slows or annoys |
|---|---|---|---|---|---|
| | | | | | |

## Every barrier becomes an issue

Within a week, each line becomes one issue with the form [Something stops me from playing](https://github.com/02perstack/under-new-management/issues/new?template=access_barrier.yml). Lines about the same place and the same equipment become one issue.

| What it did | Priority | Meaning |
|---|---|---|
| **Stops:** no way past it without help | `priority:high` | before new features in that part of the game |
| **Slows:** there is a way, but it is long or has to be known | `priority:medium` | in the next round of work on that part |
| **Annoys:** the task was finished without a detour | `priority:low` | with other work on that screen |

A barrier that makes somebody ill, such as flicker or motion that cannot be stopped, is always `priority:high`.

Then add it to the [public list](ACCESSIBILITY.md#known-barriers) with its state and the way past it. Send the people who took part the link, and tell them what was fixed and what was not.

## When this is done

- Several disabled players have tried the three tasks with their own equipment and were thanked.
- Every line is an issue with a priority, and is in the public list.
- [Accessibility](ACCESSIBILITY.md) and the [report](ACCESSIBILITY_REPORT.md) say what was tried, on which version and with which equipment. They never say that the game is accessible because somebody finished a task.
