# New-Stage Workshops (build 8)

> Codes in brackets, such as PX-071 or ACC-290, link this text to rows in the project's requirements ledger. Build numbers such as "build 17C" name the development build that added a feature. See [IDs you will meet](../docs/README.md#ids-you-will-meet).

Three single-shift workplace scenarios use the process stages added in build 7. In each one,
nobody starts qualified for the new stage. Nothing ships until someone is trained, so training is
the first decision.

| Scenario | Route | New stage(s) | First decision |
|---|---|---|---|
| Sheet-Metal Enclosures (`sheet-metal-enclosures.json`) | Cutting → Forming → Welding → Finishing → Inspection | Forming, Welding, Finishing | Train Dara in Finishing |
| Machined Pump Parts (`machined-pump-parts.json`) | Cutting → Machining → Assembly → Inspection | Machining | Train Jun in Machining |
| Control Panel Build (`control-panel-build.json`) | Cutting → Assembly → Electrical → Inspection | Electrical | Train Nia in Electrical |

Stations carry their catalogue processing times. Order routes do not set operation minutes, so
replacing a machine with a faster catalogue machine changes the result.

With the trainee started at minute 0, every order ships on time (checked by `new_stage_content_tests.gd`).
With nobody trained, nothing ships. Each budget covers payroll plus one median catalogue machine for
the scenario's dearest stage. It cannot buy the premium line (checked by `economy_balance_tests.gd`).

Campaign product plans add one module per new stage: Formed housing, Machined fittings,
Welded frame, Powder-coated finish and Wired control panel. Saving such a plan lists the missing
machine and skill, adds the stage to training and commissioning, and routes the next shift's orders
through it.
