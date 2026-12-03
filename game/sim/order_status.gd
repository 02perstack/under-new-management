extends RefCounted
## E2: the order status groups. Every module asks these instead of writing its own list, so a new
## status is added in one place. No preloads, so any module can use it without a cycle.

## Not yet released to the floor.
const UNRELEASED=["Backlog","Scheduled"]
## Released and counted against the WIP limit.
const WIP=["Waiting","Assigned","Automated transfer","Blocked output"]
## Occupying a floor tile: WIP plus finished work still standing on the floor.
const ON_FLOOR=WIP+["Ready to dispatch","Component ready"]
## Sitting at a stopping point between operations, where held lots can be inspected or reworked.
const RESTING=["Waiting","Ready to dispatch","Blocked output","Component ready"]
## Production is complete; nothing more happens on the floor.
const FINISHED=["Delivered","Consumed","Component ready","Ready to dispatch","In transit"]
## Packed and leaving, or left, for the customer.
const OUTBOUND=["Ready to dispatch","In transit"]

static func is_unreleased(job: Dictionary) -> bool: return job.status in UNRELEASED
static func is_wip(job: Dictionary) -> bool: return job.status in WIP
static func is_on_floor(job: Dictionary) -> bool: return job.status in ON_FLOOR
static func is_resting(job: Dictionary) -> bool: return job.status in RESTING
static func is_finished(job: Dictionary) -> bool: return job.status in FINISHED
static func is_outbound(job: Dictionary) -> bool: return job.status in OUTBOUND
