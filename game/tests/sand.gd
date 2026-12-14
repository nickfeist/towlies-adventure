extends SceneTree
## Check actual footfall events on the playable dunes with --fixed-fps 60.

func _initialize() -> void:
	check.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func check() -> void:
	var world := preload("res://dunes.tscn").instantiate()
	root.add_child(world)
	var player: CharacterBody3D = world.get_node("Player")
	var trail := world.get_node("SandTrail")
	player.yaw = 0.
	await frames(25)
	assert(trail.next_print == 0 and trail.spray.visible_instance_count == 0)

	Input.action_press("forward")
	await frames(84)
	var walked: int = trail.next_print
	assert(walked >= 5 and trail.spray.visible_instance_count == 0)
	var last_x := 0.
	for i in walked:
		var mark: Decal = trail.prints[i]
		assert(mark.visible and mark.cull_mask == 2)
		assert(mark.position.x * last_x <= 0., "Footprints should alternate")
		assert(is_equal_approx(mark.position.y, world.height(mark.position.x,mark.position.z)))
		last_x = mark.position.x

	Input.action_press("sprint")
	await frames(48)
	assert(trail.next_print > walked and trail.spray.visible_instance_count > 0)
	var running: int = trail.next_print
	assert(absf(trail.prints[running-1].position.y) > .05, "Expected prints on a slope")
	Input.action_press("hop")
	await frames(3)
	Input.action_release("hop")
	Input.action_release("forward")
	Input.action_release("sprint")
	assert(not player.is_on_floor())
	var grains: int = trail.next_particle
	for i in 70:
		if player.is_on_floor():
			break
		assert(trail.next_print == running)
		assert(trail.next_particle == grains or trail.spray.visible_instance_count == 0)
		await physics_frame
	assert(player.is_on_floor() and trail.next_print == running+2)
	assert(trail.spray.visible_instance_count > 0 and trail.next_particle != grains, "Landing spray missing")
	await frames(50)
	assert(trail.spray.visible_instance_count == 0)
	assert(trail.next_print == running+2, "Idle should leave no extra prints")

	# Advance just the trail to check fading and retirement.
	trail._physics_process(11.)
	assert(trail.prints[running].modulate.a < 1. and trail.prints[running].visible)
	trail._physics_process(4.)
	assert(not trail.prints[running].visible)
	for i in trail.PRINT_COUNT+1:
		trail.plant(Vector3.ZERO, 0., 2., 0.)
	assert(trail.prints.size() == trail.PRINT_COUNT)
	Input.action_press("reset")
	await frames(2)
	Input.action_release("reset")
	assert(trail.next_print == 0 and trail.spray.visible_instance_count == 0)
	for mark in trail.prints:
		assert(not mark.visible)
	print("Sand test passed. Walk, sprint, slopes, jump, landing, fade, reuse and reset.")
	quit()
