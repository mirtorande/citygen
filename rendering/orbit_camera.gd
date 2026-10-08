class_name OrbitCamera
extends Camera3D
## Orbit around a ground target. Left drag: rotate / tilt. Right or middle drag: pan.
## Wheel: exponential zoom. Tilt follows distance: top-down far away, near-horizontal
## close to the ground (the user's tilt drag is an offset on top of that).

const MIN_DIST := 25.0
const MAX_DIST := 4500.0

var target := Vector3.ZERO
var distance := 2200.0
var yaw := 0.6
var tilt_offset := 0.0
var ground_height: Callable = func(_p: Vector2) -> float: return 0.0

var _drag_rotate := false
var _drag_pan := false


func _ready() -> void:
	far = 20000.0
	near = 0.5
	fov = 50.0
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_drag_rotate = mb.pressed
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_drag_pan = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					distance = maxf(MIN_DIST, distance * 0.88)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					distance = minf(MAX_DIST, distance / 0.88)
		_apply()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag_rotate:
			yaw -= mm.relative.x * 0.006
			tilt_offset = clampf(tilt_offset + mm.relative.y * 0.004, -0.6, 0.6)
			_apply()
		elif _drag_pan:
			var right := Vector3(cos(yaw), 0, -sin(yaw))
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var k := distance * 0.0015
			target += (-right * mm.relative.x - fwd * mm.relative.y) * k
			target.x = clampf(target.x, -Site.HALF, Site.HALF)
			target.z = clampf(target.z, -Site.HALF, Site.HALF)
			_apply()


func _apply() -> void:
	var t := inverse_lerp(log(MIN_DIST), log(MAX_DIST), log(distance))
	var pitch := clampf(lerpf(0.12, 1.35, t) + tilt_offset, 0.05, 1.5)   # radians above the horizon
	target.y = ground_height.call(Vector2(target.x, target.z))
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	var pos := target + offset
	pos.y = maxf(pos.y, ground_height.call(Vector2(pos.x, pos.z)) + 2.0)
	look_at_from_position(pos, target, Vector3.UP)


func refresh() -> void:
	_apply()
