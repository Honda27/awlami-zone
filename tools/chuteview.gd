extends Node3D
const CH = preload("res://scripts/character.gd")
func _ready():
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 1.2
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.6
	add_child(sun)
	var c = CH.new()
	add_child(c)
	c.setup(self, Color(0.9, 0.75, 0.35))
	c.air = "chute"
	if c.chute_mesh != null:
		c.chute_mesh.visible = true
	c.global_position = Vector3.ZERO
	if c.rig != null:
		c.rig.rotation.x = -0.55  # نفس ميل وضعية الهبوط في player.gd
	var cam := Camera3D.new()
	cam.position = Vector3(3.1, 1.9, 3.1)
	add_child(cam)
	cam.look_at(Vector3(0, 2.3, 0))
	print("CHUTEVIEW chute=", c.chute_mesh != null, " vis=", c.chute_mesh.visible if c.chute_mesh else false)
