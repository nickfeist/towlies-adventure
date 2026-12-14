extends Node3D

@onready var rig: Skeleton3D = $TowlieRig/Skeleton3D
const HemMotion = preload("res://character/hem_motion.gd")
var hem: HemMotion
var clock := 0.0
var phase := 0.0
var stride := 0.0
var jump := 0.0
var squash := 0.0
var wave := 0.0
var wave_time := 0.0
var blink_time := 2.5

func _ready() -> void:
	hem = HemMotion.new(rig)
	preload("res://character/cloth.gd").dress(rig)


func reset_motion() -> void:
	phase = 0.
	stride = 0.
	jump = 0.
	squash = 0.
	hem.reset(rotation.y)

# The centre of the rounded sole in the model's rest pose, skinned by its joint.
func sole_position(side: float) -> Vector3:
	var joint := rig.find_bone("Sole.L" if side > 0. else "Sole.R")
	var skin := rig.get_bone_global_pose(joint) * rig.get_bone_global_rest(joint).affine_inverse()
	return rig.to_global(skin * Vector3(.171*side, .001, .057))

# Apply rotations in model coordinates, accounting for each joint's rest axes.
func bend(joint: String, angles: Vector3) -> void:
	turn(joint, Basis.from_euler(angles))

func turn(joint: String, rotation_basis: Basis) -> void:
	var i := rig.find_bone(joint)
	var rest := rig.get_bone_rest(i).basis
	var axis := rig.get_bone_global_rest(i).basis
	var pose := rest * axis.inverse() * rotation_basis * axis
	rig.set_bone_pose_rotation(i, pose.orthonormalized().get_rotation_quaternion())

func animate(dt: float, motion: Vector3, grounded: bool, landed: bool, waving: bool) -> void:
	var speed := Vector2(motion.x,motion.z).length()
	clock += dt
	blink_time -= dt
	if blink_time < -.09:
		blink_time = randf_range(2.6, 5.0)
	if waving:
		wave_time = 1.65
	wave_time = maxf(0, wave_time - dt)
	wave = move_toward(wave, 1.0 if wave_time > .35 else 0.0, dt*3.6)
	jump = move_toward(jump, 0.0 if grounded else 1.0, dt*6.5)
	if landed:
		squash = .105
	squash = move_toward(squash, 0.0, dt*.53)
	stride = move_toward(stride, minf(1, speed/3.4) if grounded else 0.0, dt*6)
	phase += dt * (7.2+speed*2.25) * minf(speed*2.0, 1)
	var step := sin(phase)*stride
	var bounce := cos(2.*phase)*stride
	var idle := sin(clock*2.7)
	var stretch := .006*idle + .04*jump - squash
	scale = Vector3(1-stretch*.38, 1+stretch, 1-stretch*.38)
	position.y = .029*bounce
	bend("Crown",Vector3(.11*stride+.025*idle, -.065*step, .04*step+.015*idle+.095*wave))
	hem.advance(dt,motion,rotation.y,phase,stride,grounded)
	for s in [-1.0, 1.0]:
		var tag := ".L" if s > 0 else ".R"
		var lift := wave if s > 0 else 0.0
		var swing: float = s*step
		var leg: float = -.64*swing + .54*jump*s
		bend("Leg"+tag,Vector3(leg,0,0))
		bend("Sole"+tag,Vector3(-.83*leg-.19*jump,0,0))
		bend("UpperArm"+tag,Vector3(.48*swing*(1-lift),0,
			s*(.031*idle+.54*jump+.087*stride) + lift*1.08))
		bend("Forearm"+tag,Vector3(-.23*stride,.0,lift*(1.18+.12*sin(clock*14.0))))
		var palm := Basis(Vector3.BACK, lift*(.47+.21*sin(clock*14.0)))
		turn("Hand"+tag, palm * Basis(Vector3.UP, 1.45*lift))
		var lid := rig.find_bone("Lid"+tag)
		rig.set_bone_pose_scale(lid, Vector3(1,clampf(absf(blink_time)*12,.046,1),1))
