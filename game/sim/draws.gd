extends RefCounted
## Keyed random draws (owner decision, 2026-12-07). A draw is a pure hash of the run seed, a purpose label, an
## entity id and an event index, so it never depends on how many draws came before. Ghost branches that take
## different decisions therefore see the same luck for the same event, and a save needs only the run seed.
## 32-bit FNV-1a over "purpose 0x1f entity", then two rounds of a 32-bit integer mix. 32 bits keep every product
## below 2^63: GDScript integer multiplication is not a reliable 64-bit wrap. Reference values: tests/draws_tests.gd.
const M32=0xFFFFFFFF
const MULT=0x45d9f3b

static func _mix(x: int) -> int:
	x=x ^ (x>>16)
	x=(x*MULT)&M32
	x=x ^ (x>>16)
	x=(x*MULT)&M32
	return x ^ (x>>16)

static func _fold(v: int) -> int:
	return (v ^ (v>>32))&M32

## Uniform value in [0,1) with 2^-32 resolution. Every draw needs a purpose so two mechanisms never share luck by accident.
static func unit(run_seed: int, purpose: String, entity: String, index: int) -> float:
	assert(purpose!="", "A draw needs a purpose label.")
	var h: int=2166136261
	for byte in (purpose+"\u001f"+entity).to_utf8_buffer(): h=((h ^ byte)*16777619)&M32
	return float(_mix(_mix(_fold(run_seed) ^ h) ^ _fold(index)))/4294967296.0

## True with the given probability (clamped to 0..1).
static func chance(probability: float, run_seed: int, purpose: String, entity: String, index: int) -> bool:
	return unit(run_seed,purpose,entity,index)<clampf(probability,0.0,1.0)
