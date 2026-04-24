extends CharacterBody3D

@export_category("Player Movement")
@export var move_acceleration := 10.0
@export var move_max_speed := 5.0
@export var move_decceleration := 20.0

@export_category("Camera Movement")
## The collision mask used when checking how far back the camera can move.
var cam_collision_mask : int = 0b1111111111111100
## The max distance the camera can move back when there is nothing in the way.
@export var camera_distance_max := 5.0
## The distance from an obstruction which the camera will try to keep away
## so that it isn't inside the object.
@export var camera_obstruction_gap := 0.5
## A value multiplied by the camera axis input to speed up or slowdown turning. X is horizontal, and
## Y is vertical.
@export var camera_acceleration := Vector2(4.0, 3.0)
## The limits on the camera pivot's vertical tilt. X is negative, and Y is positive.
@export var camera_vertical_limit := Vector2(-75.0, 35.0)
## The Node3D which rotates to position the camera.
@onready var camera_pivot: Node3D = find_child("CameraPivot")
## The Camera3D which follows camera_pivot and moves backwards to get the correct view.
@onready var camera: Camera3D = find_child("PlayerCamera")

@onready var visual_dummy: Node3D = find_child("VisualLookAtDummy")
@onready var visual: VisualInstance3D = find_child("Player")

const SPEED = 5.0
const JUMP_VELOCITY = 4.5

func _process(delta: float) -> void:
	_camera_look()
	_movement_check(delta)
	_rotate_to_movement()

func _physics_process(delta: float) -> void:
	move_and_slide()
	
	var space_state = get_world_3d().direct_space_state
	_camera_physics_check(space_state)

## Checks if the player should be moving.
func _movement_check(delta: float) -> void:
	## The Y rotation of the camera pivot which will influence the direction of movement.
	var rot = camera_pivot.global_rotation.y
	## The input vector for movement control. X is left to right, Y is forward to backward.
	var vector = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	## The input vector translated into a vector3 form.
	var move_dir = Vector3(vector.x, 0, vector.y)
	# Rotates the vector3 around the Y axis based on the camera pivot rotation.
	move_dir = move_dir.rotated(Vector3(0,1,0), rot)
	# Applies movement.
	velocity += move_dir * move_acceleration * delta
	
	# Deaden velocity if no input is being made.
	if vector.length() == 0.0:
		## The value which is used to deaden the velocity.
		##
		## Starts by getting the normalized negative of the current velocity.
		## Then multiplies it by delta.
		## Then it is multiplied by the velocity length divided by the max move speed. This means that it deadens less as the player slows to avoid overshooting zero.
		var deaden = -1 * velocity.normalized() * move_decceleration * delta * (velocity.length() / move_max_speed)
		velocity += deaden
		if velocity.length() <= 0.01:
			velocity = Vector3.ZERO
	
	_movement_clamp()

## Clamps the player's movement based on the max speed.
func _movement_clamp() -> void:
	velocity = velocity.limit_length(move_max_speed)

## Makse the Visual Instance element of the player look in the direction it is moving.
func _rotate_to_movement() -> void:
	if velocity.length() > 0:
		visual.look_at(global_position + velocity)

## Rotates the camera pivot based on the player's input
##
## Rotates the camera pivot around the X and Y axis to allow for vertical and horizontal looking
## respectively.
func _camera_look() -> void:
	# Reads the input along the given directions as set in the input manager.
	var look_vector = Input.get_vector("look_down", "look_up", "look_right", "look_left")
	# Creates a vector3 version.
	var v3 = Vector3(look_vector.x * camera_acceleration.y, look_vector.y * camera_acceleration.x, 0.0)
	# Applies that rotation to the pivot.
	camera_pivot.rotation_degrees += v3
	# Calls the function to clamp the vertical rotation.
	_camera_vertical_clamp()

## Clamps the camera pivot's vertical rotation.
##
## Clamps the camera pivot's vertical rotation to prevent the player from rotating too far.
func _camera_vertical_clamp() -> void:
	camera_pivot.rotation_degrees.x = clamp(camera_pivot.rotation_degrees.x, camera_vertical_limit.x, camera_vertical_limit.y)

## Determines how far back the camera is able to move.
##
## Determines how far back the camera is able to move using a raycast to check for any objects that
## might generally block it.
func _camera_physics_check(space_state: PhysicsDirectSpaceState3D) -> void:
	# Calculate the paramaters for the raycast.
	var origin = camera_pivot.global_position
	var dir = camera_pivot.global_basis.z
	var end = origin + dir * camera_distance_max
	# Query the raycast.
	var query = PhysicsRayQueryParameters3D.create(origin, end, cam_collision_mask)
	var results = space_state.intersect_ray(query)
	# If there are no obstructions, the camera is set to max distance.
	if results.size() == 0:
		camera.position.z = camera_distance_max
	# If there are obstructions, calculate the distance to it and then move the camera to that distance.
	else:
		var dist = clamp(camera_pivot.global_position.distance_to(results["position"]) - camera_obstruction_gap, 0.0, camera_distance_max)
		camera.position.z = dist
