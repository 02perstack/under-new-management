# Owner observation and follow-up rehearsal

Status: executable development workflow and a human-session fixture; no human acceptance evidence is asserted.

Open a functioning workshop and let a station begin work. Open **People desk → Floor walk**. The desk observation controls remain usable without physically moving the owner. Choose **Visit [machine] on floor** to follow the owner to its service tile. The clock pauses, and the journey does not increase production. On arrival the report shows the operator explanation, any current concern and order evidence. Use **Return to walk starting point** to return to management view.

Record a follow-up against that visit: choose a current crew member, a concrete action and a review delay in simulated minutes. Make the relevant operating choice through the ordinary controls. Advance to the review time, reopen Floor walk and choose the numbered review. Record what actually changed; leave the completion box clear if the action needs more work. Later reviews append evidence and preserve the original observation and its findings. Save, reload and confirm the original visit, accountable owner, action and review are still visible.

A completed follow-up is the player's recorded assessment, not an independent verification claim. Observe whether a first-time player can identify the original concern, find the linked order, choose an action and explain later evidence without coaching. Record wrong turns, keyboard problems, abandoned walks and whether the relationship/history wording is clear. Repeat at compact size and in Spanish with a native reviewer. Those human checks remain open.

Regression coverage: `owner_observation_tests.gd` exercises the actual owner path and return, no production gain, follow-up UI, refusal of an early review, immutable original observations, actual save/load and malformed persisted records. Existing people-surface tests retain desk observation and conversation coverage. The observation log remains bounded; unresolved follow-ups are retained when older completed visits are evicted. If all slots contain unresolved actions, review an existing action before recording another visit.
