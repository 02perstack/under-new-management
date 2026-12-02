# Work in Motion pre-release playtest gate

Send the final playtest only after the team can complete the core loop without coaching. Use earlier internal sessions to settle major changes. Final external sessions should focus on readability, pacing, balance and defects.

| Gate | Evidence available | Still needed for final sign-off |
|---|---|---|
| Visual direction | Original title and menu artwork, a stylised cutaway workshop, machine tiers, visible production states and four crew poses. | Independent legibility feedback and stronger sector and crew differentiation. |
| Navigation | Live/Build, linked inspectors, contextual Back, compact dialogs and graphical keyboard floor checks. | Full keyboard-only completion and independent time to find core actions. |
| Accessibility | Focus controls, text and display settings, motion and grid settings, channel volume and mute, and two tested window sizes. | Every panel at enlarged system scale, magnification and keyboard-only input, plus broader device coverage. |
| Onboarding | Guided First Shift and authored workshop cases pass the automated routes. | New players explain an intervention and its result without coaching, then decide whether to replay. |
| Campaign and simulation | The test matrix covers all three starts and difficulties. Exact Windows coverage includes sector commissioning, the dock case, safety checks, and component assembly. | Complete the outstanding scope in the [r41 acceptance record](REMAINING_ACCEPTANCE_R41.md). |
| Review and training | Aligned Ghost trials, exported deterministic replay, linked reports, facilitator worksheets and local rehearsals. | Independent facilitator transfer and captured learner decisions. |
| Reliability and performance | Automated suites, extracted Windows recovery and Chrome persistence. A maximum-site Windows measurement is in the release ledger. | Separate clean Windows setup, repeat performance across supported hardware and complete platform coverage. |
| Distribution | Versioned Windows, Web and source packages with release notes, checksums and feedback materials. | Clean-machine sign-off and authorised hosting access. |

## Internal rehearsal before final invitations

1. First-time player enters First Shift, spots one problem, makes a change, and explains the Ghost result.
2. Experienced player runs Your First Shift Away, including crew coverage, delegation, a disruption, recovery, review and reload.
3. Operator and facilitator run a workshop case without help and identify what transfers to their work and where the model simplifies it.
4. Triage every blocker or recurring confusion. Fix or defer scope explicitly. Repeat the affected path before freezing the build.

Accept minor tuning and polish findings in the final playtest. Reopen the candidate for crashes, lost progress, blocked onboarding, misleading metrics, or a repeated inability to navigate core tasks. Gameplay and workshop validation are separate from predictive validation against observed factory data.
