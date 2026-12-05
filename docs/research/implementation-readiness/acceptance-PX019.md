# WIM-ACCEPT-PX019-001 — independent save recovery acceptance review

Source commit: da2bf3dc65cb887b5e354fb7f57de18da4d0ba30. Review date: 2026-12-04. Evidence type: inspected source and recorded CI, not local runtime execution.

## Recommendation: keep #13 open pending bounded acceptance reconciliation

The [feature](https://github.com/02perstack/work-in-motion-/issues/13) says Continue shows save time, place and backup status and every mode recovers without losing the last valid save. Its four technical tasks #79, #90, #91, #92 are closed. The independent [PX-019 register entry](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/harness/requirements.json) additionally describes a **thumbnail** and accepts from title a distinct mode, site, shift, time and last save for the recommended file; recovered backup must clearly identify and resume displayed state. Do not infer that the thumbnail was waived.

| Acceptance slice | Current evidence | Disposition |
|---|---|---|
| One system registration | game/sim/simulation.gd systems() 3322–3356; registry order preserves SitePlacement last. #13 decision 7396811034 explicitly keeps other per-minute phases in tick. | Source supports approved bounded registry; do not refactor tick wholesale. |
| Continue and Load shared metadata | game/ui/shell.gd open_title() 193–210, save_description() 758–770, open_load() 772–785; game/main.gd read_slot() 1545–1556. Mode, workshop name/campaign sector, shift/minute, saved_at if present, backup status. | Source confirmed text path. Verify actual rendered title in all modes; generic Sandbox/Training label may not communicate site; historical saves may lack saved_at. |
| Thumbnail | open_title calls title_action with save_description; title_action creates text label, not save-derived image. | Register description versus feature criterion discrepancy; implement representative thumbnail or obtain explicit scope reconciliation. No evidence of thumbnail on this path. |
| Every-mode migration | tests/save_format_tests.gd older_saves_load_through_a_clean_slot() covers reconstructed format 2 training/sandbox/workplace; campaign baseline migrations and actual clean-slot path also in tests/save_integrity_tests.gd. fixtures/README.md distinguishes real older saves and reconstructions. | Automated source coverage; not evidence of real historical build for other three modes. |
| Last valid save retention | [PR #186](https://github.com/02perstack/work-in-motion-/pull/186), tests/save_recovery_tests.gd recovery_in_every_mode(): training with/without Ghost, campaign, sandbox, workplace. A/B writes; corrupt B; load A; compare current, Ghost, opening state; C write preserves A bytes; corrupt both; refuse without changing live model/Ghost. | Strong test coverage; no need to recreate #92. |
| Recommended slot | shell.latest_slot() selects greatest modified time of readable candidate. read_slot() supplies chosen primary/backup metadata and restore path. | Add/locate multi-slot proof where newest damaged primary falls back to older backup; expected selection based on actual readable file time; explicitly verify displayed state equals resumed state. |
| Write failure | main.save_game() 1519–1543 validates temporary payload, copies valid prior primary, renames temp. | Do not claim injected filesystem failure or crash proof from data-corruption tests; final package platform checks still required. |

CI run [47367353667](https://github.com/02perstack/work-in-motion-/actions/runs/47367353667) returned success on this exact main commit. Not independently run here; this is source-level evidence, not commercial acceptance.

## Minimal remaining check

1. Search current UI and scope decisions for thumbnail deferral before creating a task. If not recorded, resolve the register description with owner through Cairn; do not silently remove it.
2. In existing shell_navigation_tests.gd or save_recovery_tests.gd, build isolated slots with different known modification times (or controlled timestamp selection test), one damaged newest primary with a valid backup. Compare recommendation, metadata and restored normalized state. Include no readable slot, both damaged, and old saved_at missing; do not fabricate a wall time for legacy data.
3. Use existing shell title/Load journeys for campaign, sandbox, training and workplace. Verify mode, meaningful available place, shift/time, persisted timestamp or explicit unknown, backup status, and keyboard/small-window/locale layout; record exact screenshots and candidate build hash.
4. Full harness verify; final human/platform acceptance and register reconciliation remain separate. No automated closure is recommended.

No new production implementation, task or release status changes.
