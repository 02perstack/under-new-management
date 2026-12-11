# Integrated Windows candidate checklist

> **Archived 2026-12-03.** Superseded by [BACKLOG.md](../BACKLOG.md) (development work) and [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md) (person checks). Kept for history; links to files that no longer exist are left as they were.

This consolidates DESIGN_BACKLOG, REVIEW_IMPLEMENTATION, PROJECT_BRIEF, RELEASE_CANDIDATE, the role audit, and the 100-game benchmark. Keep the existing isometric simulation, local saves, Ghost and workshop paths as the baseline. Check a requirement only after its acceptance test.

The [r8 audit work queue](DESIGN_BACKLOG.md#r8-audit-backlog-and-traceability) adds AUD-01 through AUD-12 with owners, dependencies and acceptance evidence. Record each task's status here with the build, test result and remaining external evidence. The source audit preserves all 628 role entries and 20 developer/tester perspectives.

Use the [integrated implementation backlog](IMPLEMENTATION_BACKLOG.md) for the combined build and test sequence. The [fun and visual review](../../Work-in-Motion-r34-Fun-and-Visual-Review.md) records the Rush Order walkthrough and the next player tests.

## Current candidate

Use the [r41 acceptance record](REMAINING_ACCEPTANCE_R41.md) for outstanding design, QA and independent evidence. The release ledger (`RELEASE_LEDGER.md`, in git history) records which tests ran on each version. Use the [release rehearsal](../../Training/Release-rehearsal.md) for clean-machine, fresh-player and facilitator sessions.

## Baseline and earlier verification

| Area | Existing baseline | Remaining acceptance |
|---|---|---|
| Game shell | In-game menu, named slots, autosave and backup | Title, mode picker, pause, settings, save browser, progress protection, quit and resume. Verify an extracted build through all transitions. |
| Live / Build | Separate modes, collapsible panels, alerts, station actions | Unified contextual navigation and Back, responsive controls, keyboard and text scaling, readable status at normal zoom. |
| Art and audio | Isometric workshop and 3D equipment renders | Consistent characters and props, handoff and machine animation, audio controls and title presentation. |
| Sandbox | Practice, scenario import, footprints of one tile, station names and outage windows | Site setup, geometry and placement, receiving and dispatch, clearance, equipment footprints, belts, capacity and scenario editing. Verify original and custom maps, save and Ghost. |
| Production and people | Routes, BOM, qualifications, crew planning, hiring, coaching and delegation | Buffers, tools, sector constraints, mentoring, relationships, wider decision authority, and scheduled incident response. |
| Quality and reliability | Hold, wear, breakdown, setup and tooling causes, repair | Sampling, suspect batches, scrap and material usage, evidence-led investigation, recovery and follow-up. |
| Commercial and campaign | Bids, terms, customer history, suppliers, three starts and commissioning | Capacity-aware promises, distinct sectors and starts, scope, risks and benefits. Complete a campaign from each origin. |
| Ghost and education | Aligned branches, stress trials, exports, role scenarios | Guided opening, named variants, independent disruptions, debrief, and the integrated Your First Shift Away case. |
| Windows release | r6 package and development tests | Versioned ZIP from the integrated sources, launch notes, training and feedback form, migration and recovery checks, and packaged launch smoke. |

External checks require fresh players, an independent Windows environment, and a facilitated session. Real-world decision support additionally requires observed factory data and calibration. Record those separately from local test results.

## r7 verification

- Title, pause, guided comparison, save metadata, overwrite confirmation and resume of a small workshop are integrated. Display options and master volume are available. Per-channel audio, remapping, text scaling and fully responsive navigation remain open.
- Reusable 3D worker, equipment, pallet and crate renders are integrated. Full task animations, audio cues, and broader scene polish remain open.
- The visual site editor covers floor shape, size and entry/exit. Validated scenario data covers station footprints, timed outages and capacity-limited transfer links. Machine and link authoring still uses JSON. Clearance and congestion analysis remain open.
- Your First Shift Away runs to close with both an unmanaged baseline and delegated purchasing. Deeper people, quality and commercial mechanics remain open.

## Browser target

- r10 was tested in Chrome under a project subdirectory. Guided First Shift ran, and Slot 1 restored the same clock, cash and queue state after reload using Continue. r11 replaces font-dependent machine markers with drawn shapes. Browser scenario import, downloads and fullscreen still need direct checks.
- GitHub publishing is pending account access. Local builds do not depend on a GitHub login.

- Browser-aware comparison downloads are wired for JSON, HTML, CSV and the latest archived experiment. Desktop export keeps its existing behaviour.
- Install the matching Godot Web template and configure a single-threaded export. Serve locally and verify rendering, storage persistence across reload, downloads, fullscreen, pause and long Ghost trials in a desktop browser before sharing a link.

## Work in Motion r10

| Owner | Integrated or verified | Remaining evidence or scope |
|---|---|---|
| Brand / saves | Work in Motion branding and version metadata. Windows data directory pinned to the previous resolved path. | Verify migration behaviour with representative player saves on a clean machine. |
| Ghost / scenarios | Supplier delay can be toggled independently; the summary names staffing and equipment delays separately. | Named variants, independently chosen severity grids, cancellation and larger-site performance. |
| Browser / release | Matching Web template, Compatibility preset, and GitHub Pages workflow. | Real browser persistence and download checks; deploy and verify Pages URL after repository access is available. |
| Integration | Existing Windows, campaign, recovery, scenario, editor and guided-shift checks remain the local baseline. | UI and simulation depth under AUD-06–12; fresh-player enjoyment, facilitator learning transfer and clean-machine evidence. |

Keep `DESIGN_BACKLOG.md` as the open work queue, `REVIEW_IMPLEMENTATION.md` as interaction criteria, and the role and benchmark documents as the origin of shared improvements. External validation is recorded separately from automated builds and tests.

## r8 integration

| Area | Added or verified locally | Remaining gate |
|---|---|---|
| Settings | Persistent title, pause and tutorial text size and scrolling keyboard focus | Factory-wide text scaling, remapping and narrower-screen usability |
| Floor investigation | Queue to order links, Back to queue, and assigned station links | General entity history, linked alerts and responsive drawers |
| Sandbox | Visual machine and handoff editor uses the existing importer | Visual incident schedule editor, physical belt lanes and clearance analysis |
| Campaign | End-to-end scenarios exercise each origin, commissioning, purchasing and equipment | Verify viable plans and balance with independent players; expand people, production, commercial and quality depth |
| Release | Windows package includes cases, notes, feedback and an automated play/save/reopen smoke path | Independent Windows machine and fresh-player/facilitator sessions |

## r9 audit follow-up

- AUD-01: Defensive save resolution and backup rotation have regression coverage for malformed nested records. Validate older player saves on an independent machine.
- AUD-02/03: Interrupted machines are marked and qualified cover can resume interrupted assignments. Imports validate handoff destinations. Physical clearance, lanes and congestion remain open.
- AUD-04/05: All waiting orders are selectable. Guided First Shift requires a committed layout change and a Ghost review. New business saves can restart from a stored shift opening. Full contextual navigation and keyboard-only play remain open.
- AUD-10: Injected paired rush orders have shared comparison identities. Named multi-variant runs and independent stress controls remain open.
- Remaining AUD-06–12 depth and external gates stay in the design backlog. Test with uncoached players and facilitators, run the extracted build on an independent Windows machine, and calibrate separately against observed operations for any predictive use.
