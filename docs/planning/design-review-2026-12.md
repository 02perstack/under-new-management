# Design review, December 2026: the first session and the reasons to play another

**Status: review, with four of the ten changes built.** Changes 1, 2 and 3 were chosen in this review and are built. The owner approved changes 5 and 10 on 2026-12-22: change 5 is built, and change 10 will be built separately in batch 13. The other five are not approved scope; each needs its own issue. Automated tests and pictures checked the built changes. No player has tried them, so every "How we would know" below is still open. This builds on [player-fun-and-safety-proposals.md](player-fun-and-safety-proposals.md) (its ids are written PF-nn) and [player-fun-research](player-fun-research/README.md) and does not repeat them.

**Limits.** No real player took part. A script pressed the real buttons of the desktop build at 1440×900 and saved pictures, and I read the pictures and the code. I could not hear the sound, and I judged motion from still pictures. "Seen" means it is in a picture or a printed figure. "Guess" means I think a player would feel it, and nobody has checked.

## What was played (2026-12-22)

| Run | What happened |
|---|---|
| Guided First Shift, following every step | 8 of 8 promises kept, the saved copy (Ghost) kept 2 of 8, for one $100 move. |
| Campaign, first site ("Empty site"), three shifts with nothing built | 0 on time in each shift. The report gave advice about machines that were not there. |
| Campaign, second site, ninety minutes, then first person | The floor and the walk read well. |
| Title, Play, Learn, Method modules, campaign map, Orders, machine card | Pictures only. |

## Sources, and how strong each one is

All opened and read on 2026-12-22. Figures are the source's own unless marked "my count".

| Source | What it says that matters here | Strength |
|---|---|---|
| Factorio developer blog, [FFF-241](https://factorio.com/blog/post/fff-241), [FFF-261](https://factorio.com/blog/post/fff-261), [FFF-342](https://factorio.com/blog/post/fff-342) (2018 to 2020) | Their tutorial told the player the same thing through several channels, and players solved the tutorial instead of learning the idea. They cut messages and gave each channel one job. | Medium. First-hand, a very close genre, small tests. |
| George Fan at GDC 2012, [reported by Game Developer](https://www.gamedeveloper.com/design/gdc-2012-10-tutorial-tips-from-i-plants-vs-zombies-i-creator-george-fan) | Let people do it instead of reading it, spread teaching out, keep very few words on screen. | Medium. One successful game, a reported talk. |
| Andersen et al., CHI 2012, [paper](https://grail.cs.washington.edu/projects/game-abtesting/chi2012/chi2012.pdf) | Over 45,000 players of three games. Tutorials helped only in the most complex one, and help given in context worked best there. Restricting the player showed no benefit. | Strong. Large experiment, but puzzle games. |
| Kao, Ballou et al., CHI 2024, [record](https://spiral.imperial.ac.uk/entities/publication/253c32f5-d124-4a23-88b5-9aaaf114608d) (abstract only) | Pre-registered, 1,699 people. Feedback that depended on success raised motivation. Simply making feedback bigger lowered it. | Strong for its own action game. Transfer to this genre is uncertain. |
| Tannenbaum and Cerasoli 2013, Human Factors 55(1), [copy](https://cebma.org/assets/Uploads/Tannenbaum-Cerasoli.pdf) | 46 samples. Debriefs improved performance by about a quarter when people reviewed specific events themselves. | Strong. Real teams, not players. |
| Clark, Tanner-Smith and Killingsworth 2016, [PMC4748544](https://pmc.ncbi.nlm.nih.gov/articles/PMC4748544/) | A better-designed version of a learning game beat the plain version by about as much as games beat other teaching (g = 0.34 and 0.33). | Strong. School ages. |
| Habgood and Ainsworth 2011, [author copy](https://shura.shu.ac.uk/3556/1/Habgood_Ainsworth_final.pdf) | Children chose to play over seven times longer when the lesson was inside the main action instead of between levels. | Good design, but the free-choice study had 16 children. |
| Ghibellini and Meier 2025, [doi 10.1057/s41599-025-05000-w](https://doi.org/10.1057/s41599-025-05000-w) (abstract only) | People do not remember unfinished tasks better, but they do tend to go back to them. | Medium to strong. A review of many studies, few of them games. |
| Steam achievement rates, public API, management and factory games | Many owners finish the first goal and far fewer the next. Good Company's campaign falls from 60.1% to 21.8%. Big Pharma falls from 49.2% to 19.2%. | Medium. Large numbers of real people, but owners who never started are included and achievements differ between games. |
| Steam reviews, 100 top-rated negative and 100 top-rated positive (English, ten games), **my count** by keyword | Negative reviews name sameness or no goals left (42), faults or an abandoned game (35), waiting (24), no challenge (10), and not being able to see what is wrong (10). | Weak to medium. Top-rated is not a random sample, and keywords give some false hits. |

I could not open Microsoft's "First Hour Experience" paper (refused), and I do not cite Kao 2020 because I only saw a search summary of it.

**What the evidence agrees on.** The drop comes right after the first goal. A clear link between "what I did" and "what happened" is worth more than louder effects. A debrief works when it is short, specific and leads to another try. In long play, sameness is the loudest complaint.

## The ten changes worth most

Ranked by player benefit against effort. Effort: S = about a day, M = a few days, L = longer.

**Why 1, 2 and 3 were built first, for a new player**
- **1:** it acts at the moment most players of similar games leave, and it costs little.
- **2:** every shift ends in this report, and a false cause teaches the wrong lesson.
- **3:** it is on screen in every shift, and a warning beside a delivered order makes all the news doubtful. It was a close call with change 4, which helps a new player as much but rewrites the whole tutorial, so it should be done as its own piece of work.

### 1. A good first shift leads somewhere · **Built** · S
- **Seen:** after 8 of 8 promises against the copy's 2, the big orange button said "Replay this shift". The guide, the foreman and the status line each asked the player to try another layout or press Restart. Nothing named another place to go.
- **Evidence:** the drop after the first goal (Steam rates), and the tendency to go back to an unfinished task (Ghibellini and Meier).
- **Player benefit:** the best moment of the first session turns into the next goal, instead of a repeat of a solved problem.
- **Built:** when every promise is kept, the big button leads from First Shift to The Rush Order, and from there to the player's own shop. A missed promise still puts Replay first.
- **How we would know:** a new player who keeps every promise presses the onward button without being told to. Measure: the share of first-time testers who start a second, different shift in the same sitting.

### 2. The report says the result, the true cause and one thing to do · **Built** · M
- **Seen:** 14 to 20 buttons beside a long page. With no machines on the floor it said "shorten the walk to Cutting or add a machine there", offered stock as the main action, and said cash does not fall for being late in a shift where cash fell by $440.
- **Evidence:** debriefs work through specific events (Tannenbaum and Cerasoli). Ten negative reviews in eight games complain that they could not see what was wrong (my count). PF-24 asks for the same.
- **Player benefit:** a lost shift can be understood, so it is worth another try. A false cause teaches the wrong lesson, which is worse than none.
- **Built:** the report opens with one sentence for the result, one for the cause and one thing to try. The cause comes from the orders' own records: a missing machine, a breakdown, or the step where late orders lost the most time. When the record does not say, no cause is given. Records and exports fold away under "More tools".
- **How we would know:** after a bad shift a tester can say in one sentence why it went badly, and it is the true reason.

### 3. News on the floor is grouped and does not contradict itself · **Built** · S
- **Seen:** at high speed up to eight labels stacked above the door, over the wall and up to the Run button. "Order at risk" stood beside an order that had just arrived on time, and trucks overlapped in one smear.
- **Evidence:** more feedback is not better feedback (Kao, Ballou et al.). Several channels saying things at once hide the one that matters (Factorio).
- **Player benefit:** the reward for a delivery and the warning for a late one can each be read at a glance.
- **Built:** one counted label for each kind of news at the door, one truck for orders that leave together, no warning for an order that has left, and no news from the shift before.
- **How we would know:** pictures at every speed show at most one label of each kind at the door.

### 4. The guide speaks with one voice · M
- **Seen:** each step is written in the guide card, in the foreman's bubble and often in the status line. At step 5, minute 46, the player is sent to the full report, which says 36 tiles walked against 33 for the copy. That looks like the move made things worse, just when the lesson says it helped.
- **Evidence:** Factorio cut exactly this. Fan asks for few words. Andersen found help in context works best.
- **Player benefit:** less reading, and the first comparison supports the lesson.
- **Change:** the foreman says what to do, the card keeps only the goal and progress, and step 5 shows the two Assembly minutes side by side in place of the report. PF-77.
- **How we would know:** words on screen per step fall by half, and testers explain why the move helped.

### 5. The campaign opens on a shop that works · **Built, approved by the owner on 2026-12-22** · S
- **Seen:** the site chosen by default is the empty one, the hardest to read. The Start button is below the bottom edge at 1440×900.
- **Evidence:** let people act first and spread teaching out (Fan). Tutorials matter most in complex games (Andersen).
- **Player benefit:** the first campaign shift has moving parts to improve, instead of a blank floor and three lost shifts.
- **Built:** "Functioning shop" is selected first and carries a "Start here" sign. Start stands above the optional choices, so it is in view at 1440×900, 960×600 and 844×390. The empty site is still there, unchanged.
- **How we would know:** fewer first campaign shifts end with no delivery.

### 6. Promises on screen tell the truth before the shift starts · **Built** · S
- **Seen:** with no machine on the floor, the ticket said an order was "On track". The largest report figure said 0 late while seven orders were past due.
- **Evidence:** the same reviews about not seeing what is wrong, and the action to result link in Kao, Ballou et al.
- **Player benefit:** the warning arrives while it can still be used.
- **Change:** a promise with no machine for one of its steps names that machine, and overdue orders count in the large "late" figure.
- **How we would know:** a test that no order reads "On track" while the floor cannot make it.

### 7. One recommended way in, others below it · **Built** · S
- **Seen:** the Play page gives six modes the same weight.
- **Evidence:** the first minutes decide whether people stay (Factorio, FFF-342). PF-80 already proposes this.
- **Player benefit:** no choice between six unknown words.
- **Change:** one large card with the next unplayed step (first shift, then Rush Order, then campaign), the rest smaller.
- **How we would know:** testers start within thirty seconds.

### 8. Lessons are offered at the moment they are needed · M
- **Seen:** Method modules is one long flat list. Every row repeats the same draft notice, and none shows what is done or where to begin.
- **Evidence:** learning inside the main action held attention far longer (Habgood and Ainsworth), and design mattered as much as the medium (Clark et al.).
- **Player benefit:** learning answers a problem the player has just had, so it does not feel like a course.
- **Change:** the report offers the one lesson that matches the cause it names. The list shows the draft notice once, progress, and a first lesson for each role.
- **How we would know:** share of lessons opened from a report compared with the list, and the retry that follows.

### 9. Coming back shows what was unfinished · **Built** · S
- **Seen:** the Continue card gives the mode, minute, date and backup state, but no goal.
- **Evidence:** the tendency to go back to unfinished tasks (Ghibellini and Meier).
- **Player benefit:** the player remembers why they wanted to come back.
- **Change:** one line on the card, for example "5 of 8 promises kept, two still open". No streaks, and no guilt (PF-23).
- **How we would know:** testers who return a day later can say what they were doing before they press Continue.

### 10. A later shift asks a new question · **Built, approved by the owner on 2026-12-22** · L
- **Seen in part:** I played only the first shifts, so this one rests on others' findings. PF-03 found that the event log is empty from shift 4 for a competent bot.
- **Evidence:** sameness and running out of goals is the largest group of complaints, 42 of 100 negative reviews in all ten games (my count).
- **Player benefit:** hour ten is different from hour two.
- **Change:** each shift from the fourth brings one known problem from the existing methods library, announced the evening before, so that preparing for it is the game. This changes balance, so it was built and tuned on its own.
- **Built:** four kinds (a planned machine stop, someone away, a late supplier, a rush order), each with at least two answers besides leaving it. On Standard and Hard only: Supported could not keep its promise to forgive a costly start. The numbers from the bots are in [shift-problems-playtest.md](shift-problems-playtest.md). No player has tried it.
- **How we would know:** no two shifts in a row share the same main constraint in bot runs, and testers can name what was different.

## What already works and should stay
- One cheap move changes the result from 2 to 8 promises, and the game shows it against a saved copy. That is a strong first lesson, made inside the game itself.
- The floor has a clear, consistent style, and in first person the machines and people can be recognised at once.
- The game says plainly what has not been reviewed.

## Not checked
Sound and music, motion at full speed, the browser build, a touch screen, long campaigns, Friday Rush, Industry Circuit, and any real person playing.
