# Work in Motion r36 · Two Loads, One Dock

Extract the Windows ZIP and run **WorkInMotion.exe** beside its PCK. Choose **Enter workshop → New game → Workshop scenarios → Two Loads, One Dock**.

- Check in short shipments, hold material for inspection and move it to a named rack. Receiving and rack space are finite. Orders reserve usable stock and workers collect it from the appropriate rack or racks.
- Follow cartons and a large crate through different routes and packing profiles. Staging has finite space and carriers leave on scheduled minutes with limited capacity.
- A scripted near miss stops Assembly. Review the incident, wait for the control check and record verification with a qualified worker. The exercise uses simulated timing and authority.
- The launch screen and menu have original Work in Motion art, distinct actions and a keyboard entry path. The campaign map supports direct site selection. Floor information uses work clipboards, stock and dock terminals and a printed shift report.
- In **Design a site → Warehouse**, place racks, set capacities and transfer time, and choose where starting material is stored.

These are optional scenario features. Existing saves and scenarios retain their previous defaults. Packing and carrier configuration and the incident schedule are currently authored in scenario JSON. The scenario uses whole-lot transfers, scripted safety incidents and fixed carrier schedules. See the implementation backlog for broader manufacturing, presentation and external verification work.

The extracted Windows build passed scripted save and backup recovery. The Windows resource pack passed the landing and menu checks and a full Two Loads, One Dock run with scripted controls and simulation actions. The exact Web ZIP opened the landing, main menu and Settings in Chrome and returned to the main menu without runtime errors. The full shift and Web save/reload need separate browser verification. Independent player and facilitator sessions remain open.
