# Case: a second simulation, or not

**For an employer who wants to read one real decision of this project.** The decision was made by the owner, Nathan Taylor. An AI tool measured, built and wrote this page; the links lead to the records.

## The problem

The game simulates a factory. The next large theme was transport: container yards, ports and rail. The factory simulation [checks every tile each minute](https://github.com/02perstack/under-new-management/issues/1849#issuecomment-8261816493). Finding one route on a site of 240 by 240 tiles [took about 58 milliseconds](https://github.com/02perstack/under-new-management/issues/1849#issuecomment-8263441741), so a port would not run smoothly. A rule of the project said that a model is never written twice.

## The choices

| Choice | For | Against |
| --- | --- | --- |
| Make the factory simulation hold a port | One model, one set of rules | Every factory shift, save and test rests on it, and the route search was already too slow |
| Write a second simulation, for terminals only | It can jump from one event to the next. A throwaway test ran a week with 19,180 containers [in about 0.6 seconds](https://github.com/02perstack/under-new-management/issues/1849#issuecomment-8263441741) | It breaks the rule. Some ideas, such as the Ghost and saving, exist twice |
| Leave terminals out | No cost and no risk | The theme is lost. The improvements for builders would have stayed |

## The decision

On 31 December 2026 the owner [allowed the second simulation](https://github.com/02perstack/under-new-management/issues/1849#issuecomment-8262585434), with two limits: for terminals only, and the rule stays in force everywhere else.

## The result

- The [rules of the first terminal](https://github.com/02perstack/under-new-management/commit/2612ced8) came on 1 January 2027, in [a folder of their own](../../game/sim/terminal). The factory simulation reads none of it.
- A player can [go on with a saved shift](https://github.com/02perstack/under-new-management/issues/1903), [find out why a container was late](https://github.com/02perstack/under-new-management/issues/1897) and [compare the shift with the same shift left alone](https://github.com/02perstack/under-new-management/issues/1900).

## What it cost, and what went wrong

- **The first version had a trick.** One simple rule was among the best in 89.5 % of 200 shifts, so there was little to think about. Drivers without a booking and a faster crane [brought the best rule down to 40.5 %](../TECHNICAL.md#no-simple-rule-always-wins) on 1 January 2027.
- **Truck visits are shorter than in real terminals:** 16 to 21 minutes in the game, 24 to 50 in [published figures of two ports](../TECHNICAL.md#truck-visits-beside-published-ones). The game leaves out the gate check, the papers and the drive.
- **Two simulations must now be looked after.** A change to the Ghost or to saving has to be thought through twice.

## Limits

- The place and many of its numbers are invented. Nothing here says how a real terminal performs.
- No record exists of anybody outside the project playing the first terminal, so it is not known whether it is fun or teaches anything.
- Two parts of the first terminal are still open: [loading a train before it leaves](https://github.com/02perstack/under-new-management/issues/1887) and [learning the yard in the first shift](https://github.com/02perstack/under-new-management/issues/1909).
- The [plan left open](https://github.com/02perstack/under-new-management/issues/1849#issuecomment-8263441741) how many weeks the first terminal may take before it is cut down or stopped.
