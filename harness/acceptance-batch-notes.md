# Acceptance implementation batch

_Formerly `harness/BUILD3.md`._

The full original open inventory is assigned in acceptance-plan.json. Work is underway
across implementation, targeted retests, specific review, platform and dependencies.
The count is not a completion percentage and broad tests never close unrelated lenses.

This integration adds portable full-session save exchange, versioned data-only scenario
packs with Workshop entry, deterministic seed challenges and local rankings, and a
Spanish primary-menu/save pilot. It fixes seven truncated freight scenario horizons and
opposing-yard deadlock. New tests exercise Friday/Saturday breaks, clock-out, wages,
maintenance and actual save/reload across Campaign and Sandbox with scheduler parity.

Portable import previews a validated file and requires confirmation before replacing the
unsaved shift. Named disk slots are retained. Scenario-pack replacement is confirmed;
pack data cannot load scripts or external resources. Seed rankings are local model-derived
results, not a tamper-proof online competition. Spanish pilot is explicitly limited;
untranslated descriptions and gameplay text use English fallback.

`python -m harness acceptance` is not an alias: use `python -m harness.acceptance`.
It evaluates explicit per-target reviewed findings, source hashes and retained proof,
then writes current-acceptance.json under evidence. Original historical records remain
unchanged. Partial findings never close a target; changed referenced files invalidate
the corresponding closure. This is a cooperative evidence control, not cryptographic
proof against a malicious reviewer with filesystem write permission.

Source commands:

```text
python -m harness trace
python -m harness verify
python -m harness.acceptance
```

The native Windows graphical rehearsal observed the Spanish title/settings menus,
numbered-challenge start and portable-save actions. It used direct Windows input in an
isolated profile. The portable-save buttons were changed to full-width stacked controls
after translated labels truncated in the original two-column arrangement. This does
not establish browser, audio, touch, high-DPI or complete player-journey acceptance.

Read final reports for actual suite results and remaining counts. The v1/v2/v3 product
release contract remains in force; this batch is a development checkpoint.
