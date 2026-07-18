class_name Wheel
extends Node3D

@export_group("Settings")
@export var parent_vehicle: Vehicle
@export var suspension_length: float = 0.75
@export var suspension_force: float = 135.0
@export var suspension_damping: float = 1.5

@export_group("Visuals")
@export var wheel_min_offset_y: float = -0.2
@export var skid_mark_points_gap: float = 0.3

@export_group("About")
@export var steering_wheel: bool
@export var driving_wheel: bool = true
@export var location: CarEnums.WheelLocation

var skid_mark_started: bool:
	get: return _skid_mark_started
	set(_value): assert(false, "skid_mark_started is read-only")
var extension_ratio: float:
	get: return _get_suspension_distance_to_collision() / suspension_length
	set(_value): assert(false, "extension_ratio is read-only")

var wheel_boxing: Node3D
var wheel_mesh: MeshInstance3D

var _suspension_raycast: RayCast3D
var _wheel_radius: float
var _wheel_distance_to_raycast: float
var _skid_mark_curve: Curve3D
var _skid_mark_started: bool
var _previous_compression_ratio: float

func _ready() -> void:
	Engine.max_fps = 60
	wheel_boxing = %WheelBoxing
	wheel_mesh = %WheelMesh
	_suspension_raycast = %SuspensionRayCast
	_wheel_radius = wheel_mesh.get_aabb().size.y / 2.0
	_wheel_distance_to_raycast = _suspension_raycast.global_position.distance_to(wheel_mesh.global_position)

func _process(delta: float) -> void:
	if parent_vehicle == null: return
	_update_wheel_offset(delta)

func _physics_process(delta: float) -> void:
	last_force = 0.0
	if parent_vehicle == null || !on_ground(): return
	_apply_suspension_force(delta)

func force_update() -> void:
	_suspension_raycast.force_raycast_update()

func on_ground() -> bool:
	if !_suspension_raycast.is_colliding(): return false
	elif _get_suspension_distance_to_collision() > suspension_length: return false
	return PhysicsRules.floor_normal_valid(_suspension_raycast)

func start_skid_mark() -> void:
	_skid_mark_started = true
	_skid_mark_curve = SkidMarksFactory.request_path(self).curve

func draw_skid_mark() -> void:
	if !_skid_mark_started: return
	elif !on_ground(): 
		end_skid_mark()
		return
	
	var hit_point: Vector3 = _suspension_raycast.get_collision_point()
	var last_point: Vector3 = Vector3.ZERO
	if _skid_mark_curve.point_count > 0:
		last_point = _skid_mark_curve.get_point_position(_skid_mark_curve.point_count-1)
	if last_point != Vector3.ZERO && hit_point.distance_to(last_point) < skid_mark_points_gap:
		return
	
	_skid_mark_curve.add_point(hit_point)
	
func end_skid_mark() -> void:
	_skid_mark_started = false

var last_force: float
func _apply_suspension_force(delta: float) -> void:
	var compression_velocity: float = (extension_ratio - _previous_compression_ratio) / delta
	_previous_compression_ratio = extension_ratio
	var force_ratio: float = 1.0 - extension_ratio
	var spring: float = force_ratio * suspension_force
	var damper: float = -compression_velocity * suspension_damping
	var total_force: float = spring + damper
	var direction: Vector3 = parent_vehicle.global_transform.basis.y

	parent_vehicle.apply_force(
		direction * total_force, 
		_suspension_raycast.global_position - parent_vehicle.global_position
	)
	last_force = total_force

func _get_suspension_distance_to_collision() -> float:
	if !_suspension_raycast.is_colliding(): return suspension_length;
	return _suspension_raycast.global_position.distance_to(_suspension_raycast.get_collision_point())

func _update_wheel_offset(delta: float) -> void:
	if !on_ground():
		wheel_mesh.position.y = lerpf(wheel_mesh.position.y, wheel_min_offset_y, delta * 20.0)
	else:
		var distance: float = _suspension_raycast.get_collision_point().distance_to(_suspension_raycast.global_position)
		distance -= _wheel_distance_to_raycast
		wheel_mesh.position.y = lerpf(wheel_mesh.position.y, -distance + _wheel_radius, delta * 20.0)
