extends RefCounted

# Each column is a chain of three damped pendulums. Angles are measured from
# vertical in Towlie's frame, so gravitational return doesn't depend on the
# angle of the preceding link. X is outward swing, Y is side-to-side sway.
const COLUMNS := 5
const ROWS := 3
const COUNT := 2 * COLUMNS * ROWS
const FREQUENCY := [26.0, 21.0, 17.0] # radians/sec
const DAMPING := [.72, .56, .44]
const LIMIT := [.39, .76, 1.14]

var bones := PackedInt32Array()
var angles := PackedVector2Array()
var rates := PackedVector2Array()
var targets := PackedVector2Array()
var last_velocity := Vector3.ZERO
var last_yaw := 0.0
var rig: Skeleton3D
var axes: Basis

func _init(skeleton: Skeleton3D) -> void:
	rig = skeleton
	for leaf in ["Front", "Back"]:
		for col in COLUMNS:
			for row in ROWS:
				var joint := "%s_%d_%d" % [leaf, col, row]
				var index := rig.find_bone(joint)
				assert(index >= 0, "Missing towel joint " + joint)
				bones.append(index)
	axes = rig.get_bone_global_rest(bones[0]).basis.orthonormalized()
	angles.resize(COUNT)
	rates.resize(COUNT)
	targets.resize(COUNT)

func reset(yaw: float) -> void:
	last_yaw = yaw
	last_velocity = Vector3.ZERO
	angles.fill(Vector2.ZERO)
	rates.fill(Vector2.ZERO)
	targets.fill(Vector2.ZERO)
	_apply()

func advance(dt: float, velocity: Vector3, yaw: float, phase: float, stride: float, grounded: bool) -> void:
	var local := velocity.rotated(Vector3.UP, -yaw)
	var accel := ((velocity-last_velocity)/dt).rotated(Vector3.UP, -yaw)
	var inertia := Vector2(accel.z, accel.x).limit_length(21.0) / 21.0
	var turn := clampf(angle_difference(last_yaw, yaw) / (dt*6.0), -1., 1.)
	var impact := clampf(-last_velocity.y / 6.45, 0., 1.) if grounded else 0.
	var falling := clampf(-local.y/6.45, 0., 1.)
	var air := 0.0 if grounded else smoothstep(-4., 4., -local.y)
	var speed := minf(Vector2(local.x,local.z).length()/5.5, 1.)
	var drag := clampf(local.z/5.5, -1., 1.) * speed
	last_velocity = velocity
	last_yaw = yaw

	for panel in 2:
		var side := 1.0 if panel == 0 else -1.0
		for col in COLUMNS:
			var x := (col-2)*.5
			var corner := x*x
			for row in ROWS:
				var i := (panel*COLUMNS+col)*ROWS+row
				var free := (row+1)/3.0
				# The advancing leg lifts the front cloth on its side, while
				# the opposite leg catches the back. The loose tips follow later.
				var beat := phase + .5 - .34*row - .38*corner
				var kick := maxf(0., side*x*sin(beat))*stride
				var flap := cos(2.*beat + x*.85)*stride*(.032 + .079*speed)
				var swing := .07*stride + kick*(.29 + .16*speed) + flap
				# The leading panel rests against the legs. The trailing
				# panel has room to stream out behind them.
				swing += maxf(0., -side*drag)*(.32 + .11*corner)
				# The airstream lifts the descending hem. A travelling ripple
				# breaks the symmetry between the two free corners in flight.
				var ripple := sin(beat*.82 + 2.4*x + side)
				swing += air*(.24+.13*corner + .14*ripple) + falling*.16
				swing -= side*(.18*inertia.x - .23*turn*x)
				var sway := -.19*inertia.y - .13*turn*side
				sway += .081*stride*cos(beat) + x*(.09*speed+.16*air)
				var pitch := swing*free*(.86+.24*corner)
				# Ease into the end of the swing before reaching the joint stop.
				if pitch > .0:
					pitch = LIMIT[row]*tanh(pitch/LIMIT[row])
				targets[i] = Vector2(pitch, sway*free)
				# Landing sends one short compression wave towards the tips.
				rates[i] += Vector2(5.3, x*1.8)*impact*free

	var steps := maxi(1, ceili(dt*120.0))
	for n in steps:
		_integrate(dt/steps)
	_apply()

func _integrate(h: float) -> void:
	# Couple neighbours across the weave. Read all positions before moving
	# any link, so a ripple travels equally well in either direction.
	for i in COUNT:
		var row := i % ROWS
		var col := floori(float(i) / ROWS) % COLUMNS
		var tension := Vector2.ZERO
		if col > 0:
			tension += angles[i-ROWS]-angles[i]
		if col < COLUMNS-1:
			tension += angles[i+ROWS]-angles[i]
		var omega: float = FREQUENCY[row]
		var torque := (targets[i]-angles[i] + .19*tension)*omega*omega
		if row > 0:
			torque += (rates[i-1]-rates[i])*4.0
		rates[i] += (torque - rates[i]*(2.*DAMPING[row]*omega))*h
	for i in COUNT:
		var angle := angles[i] + rates[i]*h
		# Limit inward travel to keep the folds clear of the legs.
		angles[i] = angle.clamp(Vector2(-.065,-.34), Vector2(LIMIT[i%ROWS],.34))

func _apply() -> void:
	for strip in 2*COLUMNS:
		var side := -1. if strip < COLUMNS else 1.
		var parent := Basis.IDENTITY
		for row in ROWS:
			var i := strip*ROWS+row
			var tilt := Basis.from_euler(Vector3(side*angles[i].x, 0., angles[i].y))
			var pose := parent.transposed()*tilt*axes
			rig.set_bone_pose_rotation(bones[i], pose.get_rotation_quaternion())
			parent = tilt*axes
