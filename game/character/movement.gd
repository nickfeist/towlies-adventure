extends CharacterBody3D

signal footfall(sole: Vector3, yaw: float, speed: float, impact: float)
signal reset_trail

@onready var towlie := $Towlie
@onready var camera: Camera3D = $"../Camera"
var yaw := .26
var pitch := .072
var zoom := 3.6
var focus := Vector3(0,.92,0)
var grace := 0.0
var queued_jump := 0.0
var was_grounded := false
var step_distance := 0.0

func _ready() -> void:
	bind("left", [KEY_A, KEY_LEFT])
	bind("right", [KEY_D, KEY_RIGHT])
	bind("forward", [KEY_W, KEY_UP])
	bind("back", [KEY_S, KEY_DOWN])
	bind("hop", [KEY_SPACE], JOY_BUTTON_A)
	bind("sprint", [KEY_SHIFT], JOY_BUTTON_LEFT_SHOULDER)
	bind("wave", [KEY_E], JOY_BUTTON_Y)
	bind("reset", [KEY_R], JOY_BUTTON_BACK)
	for i in 4:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X if i < 2 else JOY_AXIS_LEFT_Y
		stick.axis_value = -1 if i % 2 == 0 else 1
		InputMap.action_add_event(["left","right","forward","back"][i], stick)
	follow(1.0)

func bind(action: String, keys: Array, button := -1) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, .17)
	for code in keys:
		var key := InputEventKey.new()
		key.physical_keycode = code
		InputMap.action_add_event(action, key)
	if button >= 0:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP:
				zoom = maxf(2.45,zoom-.29)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom = minf(8.0,zoom+.29)
	if event is InputEventPanGesture:
		yaw -= event.delta.x*.04
		pitch += event.delta.y*.04
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x*.004
		pitch += event.relative.y*.004
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func follow(dt: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))
	if stick.length() > .17:
		yaw -= dt*stick.x*2.6
		pitch += dt*stick.y*1.9
	pitch = clampf(pitch, .035, 1.1)
	focus = focus.lerp(position+Vector3.UP*.91, 1-exp(-12*dt))
	var elevation: float = pitch + .15*towlie.stride
	var offset := Vector3(0, sin(elevation), cos(elevation)).rotated(Vector3.UP,yaw)
	camera.position = focus + offset*zoom
	# Raise the camera over intervening crests without popping through the sand.
	for i in range(1,9):
		var t := i/8.0
		var p := focus.lerp(camera.position,t)
		var surface: float = get_parent().height(p.x,p.z)
		camera.position.y += maxf(0,(surface+.26-p.y)/t)
	camera.look_at(focus)

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("reset") or position.y < -10.0:
		position = Vector3.ZERO
		velocity = Vector3.ZERO
		focus = Vector3.UP*.91
		yaw = .26
		pitch = .072
		zoom = 3.6
		towlie.rotation.y = 0
		towlie.reset_motion()
		step_distance = 0.
		reset_trail.emit()
		queued_jump = 0.0
		was_grounded = true
	var input := Input.get_vector("left","right","forward","back")
	var direction := Vector3(input.x,0,input.y).rotated(Vector3.UP,yaw)
	var speed := 5.5 if Input.is_action_pressed("sprint") else 2.8
	var target := direction*speed
	var horizontal := Vector3(velocity.x,0,velocity.z).move_toward(target,dt*21)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if input.length_squared() > .002:
		towlie.rotation.y = lerp_angle(towlie.rotation.y,atan2(direction.x,direction.z),1-exp(-16*dt))
	grace = .115 if is_on_floor() else grace-dt
	queued_jump = .135 if Input.is_action_just_pressed("hop") else queued_jump-dt
	velocity.y -= 17.5*dt
	if queued_jump > 0 and grace > 0:
		velocity.y = 6.45
		grace = 0.0
		queued_jump = 0.0
	var previous := position
	var fall_speed := -velocity.y
	move_and_slide()
	var basin := Vector2(position.x,position.z).limit_length(36.0)
	position.x = basin.x
	position.z = basin.y
	# Use actual travel so the hem also settles at the edge of the basin.
	var motion := (position-previous)/dt
	motion.y = 0.0 if is_on_floor() else velocity.y
	var previous_phase: float = towlie.phase
	var landed := is_on_floor() and not was_grounded
	towlie.animate(dt,motion,is_on_floor(),landed,
			Input.is_action_just_pressed("wave"))
	if is_on_floor():
		var speed_now := motion.length()
		step_distance += speed_now * dt
		# Both soles touch down on a jump. Ignore the initial floor snap.
		if landed and fall_speed > 2.:
			for side in [-1., 1.]:
				plant(side, speed_now, fall_speed)
		# The forward foot changes at each peak of the leg swing.
		elif step_distance > .13 and floori(previous_phase/PI+.5) != floori(towlie.phase/PI+.5):
			plant(signf(sin(towlie.phase)), speed_now, 0.)
	else:
		step_distance = 0.
	was_grounded = is_on_floor()
	follow(dt)

func plant(side: float, speed: float, impact: float) -> void:
	step_distance = 0.
	footfall.emit(towlie.sole_position(side), towlie.rotation.y + side*.21, speed, impact)
