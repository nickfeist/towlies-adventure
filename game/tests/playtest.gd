extends SceneTree
## Run with --fixed-fps 60 --script res://tests/playtest.gd. Use --headless for physics only.

func _initialize() -> void:
	check.call_deferred()

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../previews/" + label + ".png")
	var result := root.get_texture().get_image().save_png(path)
	assert(result == OK)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func check() -> void:
	var world := preload("res://dunes.tscn").instantiate()
	root.add_child(world)
	var player: CharacterBody3D = world.get_node("Player")
	await frames(28)
	print("Start ",player.position, " Grounded ",player.is_on_floor())
	assert(player.is_on_floor())
	await capture("dunes")
	Input.action_press("wave")
	await frames(2)
	Input.action_release("wave")
	await frames(35)
	await capture("wave")
	await frames(69)
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(55)
	print("Run ", player.position)
	assert(player.position.z < -3.2)
	await capture("run")
	var before := player.position.y
	Input.action_press("hop")
	await frames(2)
	Input.action_release("hop")
	await frames(18)
	print("Jump ",player.position)
	assert(player.position.y > before + .8)
	await frames(100)
	print("Landing ",player.position," Grounded ",player.is_on_floor())
	assert(player.is_on_floor())
	Input.action_release("forward")
	Input.action_release("sprint")
	Input.action_press("reset")
	await frames(2)
	Input.action_release("reset")
	await frames(20)
	assert(player.position.length() < .03)
	print("Playtest passed")
	quit()
