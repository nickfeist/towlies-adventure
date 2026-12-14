extends SceneTree
## Measure points on the imported rig in metres, independent of the camera and terrain.
const DT := 1.0 / 60.0
var towlie: Node3D
var rig: Skeleton3D

func _initialize() -> void:
	check.call_deferred()

func tip(panel: String, column: int) -> Vector3:
	var joint := rig.find_bone("%s_%d_2" % [panel, column])
	var p := Vector3((column-2)*.195, .24, .18 if panel == "Front" else -.18)
	var skin := rig.get_bone_global_pose(joint) * rig.get_bone_global_rest(joint).affine_inverse()
	return skin * p - p

func gait(speed: float) -> float:
	var trail := 0.
	var difference := 0.
	for i in 90:
		towlie.animate(DT, Vector3.BACK*speed, true, false, false)
		if i >= 30:
			trail -= tip("Back", 0).z
			difference = maxf(difference, absf(tip("Front", 0).z-tip("Front", 4).z))
	assert(difference > .035, "The front corners should swing independently")
	return trail / 60.

func check() -> void:
	var world := preload("res://dunes.tscn").instantiate()
	root.add_child(world)
	var player := world.get_node("Player")
	player.set_physics_process(false)
	towlie = player.get_node("Towlie")
	rig = towlie.rig
	var walk := gait(2.8)
	var run := gait(5.5)
	assert(walk > .03 and run > walk + .04)
	towlie.reset_motion()
	assert(tip("Back", 0).length() < .001)

	# Standing jump isolates air lift and landing from the repeating gait.
	for i in 45:
		towlie.animate(DT, Vector3.UP*(6.45-17.5*i*DT), false, false, false)
		if i == 10:
			assert(tip("Front", 0).length() < .01)
	assert(tip("Front", 0).z > .07 and tip("Back", 4).z < -.07)
	towlie.animate(DT, Vector3.ZERO, true, true, false)
	assert(tip("Back", 4).z < -.06, "Landing should preserve momentum")
	for i in 60:
		towlie.animate(DT, Vector3.ZERO, true, false, false)
	for panel in ["Front", "Back"]:
		for column in 5:
			assert(tip(panel, column).length() < .001, "Hem did not settle")
	print("Hem motion passed. Mean rear trail in metres at walk and run ", walk, " / ", run)
	quit()
