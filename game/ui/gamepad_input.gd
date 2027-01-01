extends RefCounted

const BUTTON_KEYS={
	JOY_BUTTON_A:KEY_ENTER,
	JOY_BUTTON_B:KEY_ESCAPE,
	JOY_BUTTON_DPAD_UP:KEY_UP,
	JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT:KEY_LEFT,
	JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
	JOY_BUTTON_LEFT_SHOULDER:KEY_TAB,
	JOY_BUTTON_RIGHT_SHOULDER:KEY_TAB,
	JOY_BUTTON_START:KEY_ESCAPE
}

static func to_key(event: InputEventJoypadButton, floor_shortcut: Key) -> InputEventKey:
	var key: Key=BUTTON_KEYS.get(event.button_index,KEY_NONE)
	if event.button_index==JOY_BUTTON_Y: key=floor_shortcut
	if key==KEY_NONE: return null
	var keyboard_event=InputEventKey.new()
	keyboard_event.keycode=key
	keyboard_event.pressed=event.pressed
	keyboard_event.shift_pressed=event.button_index==JOY_BUTTON_LEFT_SHOULDER
	keyboard_event.set_meta("controller",true)  # not typed, so the controller stays the input in use
	return keyboard_event

static func stick_direction(value: float, previous: int) -> int:
	if absf(value)>=0.65: return 1 if value>0 else -1
	if absf(value)<=0.35: return 0
	return previous

## A stick's push without the wobble around its middle: nothing up to DEAD, then smoothly up to 1.
const DEAD=0.2
static func dead_zone(push: Vector2) -> Vector2:
	return push.normalized()*clampf((push.length()-DEAD)/(1.0-DEAD),0.0,1.0)

## An open menu, question or dialog is a window of its own and the floor never sees its buttons: they do there what they
## do elsewhere. The engine moves through windows with the D-pad by itself.
const WINDOW_BUTTONS=[JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_START]
static func steer(window: Window) -> void:
	window.window_input.connect(func(event: InputEvent):
		if event is InputEventJoypadButton and event.button_index in WINDOW_BUTTONS:
			window.get_tree().root.push_input.call_deferred(to_key(event,KEY_NONE)))
