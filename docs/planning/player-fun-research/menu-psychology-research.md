# Intuitive and good-feeling menus: the evidence, and what it means for our game

Goal: a person who has never seen the game finds their way, and feels capable and in control while doing it.
Method: one or two searches per theme (11 in all), reading summaries, not full papers. Each claim is graded:
**Strong** = meta-analysis or replicated experiments · **Moderate** = good studies, narrow setting · **Practitioner** = industry advice, no controlled test.
Where I only saw a secondary summary I say so. Nothing here has been tested on our game.

---
## 1. The evidence

### 1.1 Motivation: autonomy, competence, relatedness (Self-Determination Theory)
- Ryan, Rigby and Przybylski (2006, *Motivation and Emotion*), four studies: perceived in-game **autonomy** and **competence** went with enjoyment, preference for the game, and well-being change after play. A later large analysis (Oxford thesis, 87,321 players) links **relatedness** to higher well-being. *Moderate.* The PENS questionnaire measures this; I did not see its items.
- One modelling paper calls competence and relatedness the "core catalysts" and autonomy "supporting". A single framing, not consensus.
- **Meaning for us:** every screen should make the player feel *in charge* (choice that is real, easy to undo), *capable* (clear next step, success they can see), and *connected* (training with others, leaderboards that are local and friendly, a facilitator). Menus are where autonomy is won or lost.

### 1.2 Number of choices
- **Hick-Hyman law:** decision time rises with the number of options, logarithmically (doubling options does not double time). It weakens or vanishes when options are familiar or the person already decided. *Strong for reaction tasks, weaker as a rule for menus.* Practitioners combine it with grouping and progressive disclosure (credited to Nielsen).
- **Choice overload:** the 2010 meta-analysis (Scheibehenne, Greifeneder, Todd; 50 experiments, n = 5,036) found the average effect **near zero** and highly variable; more choice sometimes helped, especially when people already knew what they wanted. No reliable conditions found. *Strong evidence that "fewer is always better" is wrong.*
- **Meaning for us:** do not cut options to hit a magic number. Group them, put the likely one first, and let people who know what they want jump straight to it (search, remembered last choice). Our earlier "max 5 visible choices" rule is a convention, not a finding; treat it as a starting point to test.

### 1.3 Defaults
- Meta-analysis of 58 default studies (n = 73,675): d = 0.68; a pre-selected option is chosen about **27% more often** in a two-option choice. Effect varies by domain, is stronger when the default reads as the designer's recommendation, and some studies find none or a negative effect. *Strong, but outside games.* A review also notes defaults can reduce autonomy, and forced active choice can offset that.
- **Meaning for us:** the default must be the best choice for most people, and *labelled as recommended* ("Standard · recommended"). For training, anything that affects record comparability should default to the standard rules and say why. Ethical rule: never default people into something that benefits us over them (see 3).

### 1.4 Progress and unfinished business
- **Endowed progress** (Nunes and Drèze 2006): a loyalty card that starts with 2 of 10 stamps already filled was completed more often than a blank 8-stamp card. Works best with a stated reason. *Moderate (field study); progress *bars* not directly tested.* Unrecognised progress can demotivate.
- **Goal gradient:** effort rises as a goal nears (Hull's rat studies, later consumer work). *Moderate.*
- **Zeigarnik effect:** unfinished tasks stay active in mind (1920s, small study), so a visible "continue" can pull people back; ambiguous endings feel negative. *Weak evidence base, widely used.*
- **Meaning for us:** Learn path and Campaign show steps already done from the first minute (e.g. "Step 1 of 6: you've already seen the floor"). Continue always names the unfinished thing. Every session ends with a clear resolved ending, not a cliff.

### 1.5 First and last moments (peak-end)
- People judge an experience mostly by its **most intense moment and its end**, and neglect duration (Kahneman et al. 1993; NN/g). First impressions anchor later judgment. Does not hold for day-long retrospective judgments. *Moderate.*
- **Meaning for us:** design three deliberate moments: the *first 30 seconds* (title to first action), one *peak* per mode (the first machine placed, first order shipped), and the *end* of every session (summary that celebrates one concrete thing the player did well, then the next step).

### 1.6 Difficulty and flow
- Challenge-skill balance goes with more flow in experiments (Tetris, puzzle games). But **constant balance is not optimal** (Baumann et al. 2016), players tolerate overload better than boredom (small n = 45), and in a CHI 2016 study most players preferred to **choose** difficulty manually; automatic adjustment didn't clearly improve experience and can break immersion. *Moderate, small studies.*
- **Meaning for us:** offer difficulty as a visible player choice with honest descriptions, not hidden adaptation (matches our preset chips). Pocket Factory may adapt quietly because stakes are low; Training Sim should not (records must be comparable).

### 1.7 Learning and onboarding
- Serious games vs conventional teaching: meta-analyses report moderate-to-large gains (d about 0.64 in one), higher when **supplemented by other instruction, spread over multiple sessions, and played in groups**. *Strong-ish; heterogeneous.* Effects on motivation are less stable than on knowledge (gamification meta-analysis).
- Onboarding: teach the core loop first in short pieces at the moment they're relevant, defer everything non-essential (Apple, Roblox guidance). Retention is measured by a funnel of who completes each step. *Practitioner.* "Learn through level design" (Celeste, Baba Is You) is an example, not a study.
- **Meaning for us:** facilitator-led sessions and debriefs are evidence-backed features, not extras; put them forward. Learn teaches one idea per step, at the moment it is needed.

### 1.8 Feedback and "juice"
- Practitioner and a few academic papers: small responsive effects (click sound, press animation, a pop on success) raise perceived quality and satisfaction; **sound carries much of the effect**; **latency** matters. A KIT paper notes the field lacks controlled experiments, and I found no menu-specific studies. *Practitioner.*
- **Meaning for us:** every press gets sound and a visible response within one frame; stamps and paper sounds fit our theme. Keep it subtle and optional (reduced motion and sound settings already exist). A/B test it rather than assume.

### 1.9 Recognition over recall, affordance, consistency
- Nielsen's heuristics (recognition rather than recall; consistency; visibility of status). I did not retrieve the heuristic page; this is from background knowledge, *well-established practitioner*.
- **Meaning for us:** show things instead of asking people to remember them (picture cards, "last played", summary line before Start). Same layout on every page so learning it once is enough (already the plan).

---
## 2. How this shapes each part of the menu

| Design choice | Evidence behind it | Risk if wrong |
|---|---|---|
| Continue is first and dominant, names what it resumes | Zeigarnik, convention, autonomy (fast return) | Wrong product resumed; say it plainly |
| Pocket Factory and Training Sim as two buttons | Expectation matching, Hick (two clear doors) | Players choose the wrong one; add one-line promise on each |
| Role as cards, with "you run the bench / shift / business" | Recognition over recall, autonomy | Roles mean nothing to newcomers; pictures and first-person wording |
| Preset chips + Custom | Defaults (recommended chip), manual difficulty preference (CHI 2016), per-mechanic options | Too many Custom controls; keep behind the chip |
| Summary line above Start | Recognition over recall, competence (no surprises) | Becomes jargon; plain words |
| Steps already ticked on Learn path | Endowed progress, goal gradient | Feels fake if no reason is given; say "You've already completed X" |
| Resolved ending screen with one named success | Peak-end, competence | Praise that isn't earned reads as patronising; base it on real results |
| Sound and press feedback on every control | Game feel (practitioner) | Annoying; keep short and mutable |
| Facilitator mode and debrief promoted | Serious-game meta-analyses | Hidden because "advanced"; give it a real button (done) |

## 3. Guard rails (what not to do)
- **No dark patterns.** The default research shows how strong defaults are; use that to help players, never to push spending or time. Pocket Factory is an incremental game, the genre where streaks, timers and "come back or lose it" mechanics are common. We do not use loss-based nudges, fake urgency or paywalled progress. (Principle I am setting; I did not research incremental-game ethics in depth.)
- **Honest progress.** Endowed progress only with a stated, true reason.
- **Training integrity.** Anything that makes a learner's record incomparable is locked and explained.
- **Accessibility first.** Every feedback effect has an off switch; no information carried only by colour or sound.
- **Undo is visible.** Autonomy needs the ability to go back: Back top-left, Escape everywhere, "Change role" always reachable.

## 4. Where I could not find or confirm evidence
- Menu-specific juice studies; game main-menu A/B results; Two Point Hospital's own new-game flow.
- PENS items and Fong et al. (2014) flow meta-analysis (named, not read).
- Overjustification (rewards undermining intrinsic motivation): no source returned. It matters for stars and leaderboards in Training Sim; needs a targeted search before we lean on stars heavily.
- Choice-overload findings are mostly shopping, not games.

## 5. How to find out if it works (cheap, before more building)
1. **Five-person hallway test** of a clickable mock of the title and one setup sheet. Task: "start a game you'd enjoy" and "continue yesterday's game". Measure: time to first action, wrong turns, what they say they expected.
2. **Three questions after**: "Did you feel in control?" "Did you know what would happen next?" "How did it feel to finish?" (maps to autonomy, competence, peak-end). Optionally the PENS short form.
3. **Training-side check** with a real facilitator: can they set up a session without help in under 3 minutes?
4. In-game metrics already cheap to record locally: time from title to first placed machine, share who press Back from each page, share who open Custom.

## 6. Questions for you
1. Is the player of Pocket Factory also the trainee, or a different audience (public/phone)? It changes how much we should lean on the training records.
2. Are stars and leaderboards wanted in Training Sim? Evidence on rewards is unresolved.
3. Who are the first five testers we can get?

## Sources (all via web search summaries)
- https://link.springer.com/content/pdf/10.1007%2Fs11031-006-9051-8.pdf (Ryan, Rigby, Przybylski 2006)
- https://selfdeterminationtheory.org/player-experience-of-needs-satisfaction-pens/
- https://ora.ox.ac.uk/objects/uuid:4b177017-13d3-45ab-80e4-5aaa42961a7c/files/ddn39x1998
- https://abcwest.cogs.indiana.edu/pmwiki/pdf/scheibehenne.options.2010.pdf (choice overload meta-analysis)
- https://business.columbia.edu/faculty/research/when-and-why-defaults-influence-decisions-meta-analysis-default-effects
- https://ideas.repec.org/a/oup/jconrs/v32y2006i4p504-512.html (endowed progress)
- https://www.nngroup.com/articles/peak-end-rule/ · https://www.nngroup.com/videos/zeigarnik-effect/
- https://ixdf.org/literature/article/the-hick-hyman-law-an-argument-against-complexity-in-user-interface-design
- https://www.nngroup.com/videos/hicks-law-long-menus/
- https://www.uni-trier.de/fileadmin/fb1/prof/PSY/PGA/unterlagen/BaumannL%C3%BCrigEngeser_Flow_MOEM_2016.pdf
- https://www.cs.mcgill.ca/~jeromew/data/COMP766/CHI2016/p5595-smeddinck.pdf
- https://link.springer.com/article/10.1007/s10648-019-09498-w · https://pubmed.ncbi.nlm.nih.gov/33196609/
- https://developer.apple.com/app-store/onboarding-for-games/ · https://create.roblox.com/docs/en-us/production/game-design/onboarding
- https://arxiv.org/pdf/2011.09201 (juice) · https://eprints.staffs.ac.uk/8527/1/3677084.pdf
