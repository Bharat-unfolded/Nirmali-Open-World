extends Node3D
## Nirmali — From Zero to Empire (Godot foundation build)
## Procedural first slice: third-person character, bazaar street, drivable car,
## day/night sun + shadows, walking NPCs, Hindi HUD.
## Honest scope: this is a foundation, NOT GTA-level. Character/world are
## built from primitives with human proportions; real models come later.

const FONT_PATH := "res://fonts/NotoSansDevanagari-Regular.ttf"

var player: CharacterBody3D
var player_body: Node3D
var limbs := {}
var cam_rig: Node3D
var camera: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.32
var walk_phase := 0.0
var vel_y := 0.0

var car: Node3D
var car_wheels: Array = []
var driving := false
var car_speed := 0.0
var car_steer := 0.0

var sun: DirectionalLight3D
var env: Environment
var time_of_day := 0.35  # 0=midnight 0.5=noon
var day_length := 240.0  # seconds per full day

var npcs: Array = []
var colliders: Array = []  # AABB list for car/simple blocking
var hud_label: Label
var prompt_label: Label
var money := 500
var mission := 1
var mission_label: Label
var dialogue_label: Label
var dialogue_timer := 0.0
var marker: Node3D
var marker_pos := Vector3(13, 0, 44)
var frames := 0
var screenshot_mode := false

func _ready() -> void:
	screenshot_mode = "--screenshot" in OS.get_cmdline_user_args() or "--screenshot" in OS.get_cmdline_args()
	_build_environment()
	_build_world()
	_build_player()
	_build_car(Vector3(4.5, 0, 14))
	_build_npcs()
	_build_hud()
	_build_mission_marker()
	if not screenshot_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------- helpers ----------
func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _box(parent: Node, pos: Vector3, size: Vector3, c: Color, collide := false, rough := 0.85, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(c, rough, metal)
	mi.mesh = mesh
	mi.position = pos
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		mi.position = Vector3.ZERO
		body.add_child(mi)
		body.add_child(shape)
		parent.add_child(body)
		colliders.append(AABB(pos - size * 0.5, size))
	else:
		parent.add_child(mi)
	return mi

func _cyl(parent: Node, pos: Vector3, radius: float, height: float, c: Color, sides := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.material = _mat(c)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func _cone(parent: Node, pos: Vector3, radius: float, height: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.05
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.material = _mat(c)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func _sphere(parent: Node, pos: Vector3, radius: float, c: Color, scale_v := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 12
	mesh.material = _mat(c, 0.7)
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi

func _sign(parent: Node, pos: Vector3, text: String, c := Color(1, 0.9, 0.4), size := 96) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = c
	l.outline_size = 12
	l.outline_modulate = Color(0.1, 0.05, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.position = pos
	if ResourceLoader.exists(FONT_PATH):
		l.font = load(FONT_PATH)
	parent.add_child(l)
	return l

# ---------- environment / day-night ----------
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.68, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.72, 0.85)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.92)
	env.fog_density = 0.004
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)

func _update_sun(delta: float) -> void:
	time_of_day = fmod(time_of_day + delta / day_length, 1.0)
	var ang := (time_of_day - 0.25) * TAU  # sunrise ~0.25, noon 0.5, sunset 0.75
	var elev := sin(ang)
	sun.rotation_degrees = Vector3(-maxf(rad_to_deg(ang), -80.0) if elev > -0.2 else 80.0, -35.0, 0)
	var day := clampf(elev * 1.6 + 0.25, 0.0, 1.0)
	sun.light_energy = lerpf(0.06, 1.25, day)
	sun.light_color = Color(1, 0.62, 0.38).lerp(Color(1, 0.96, 0.9), clampf(elev * 2.2, 0.0, 1.0))
	env.background_color = Color(0.03, 0.05, 0.12).lerp(Color(0.45, 0.68, 0.92), day)
	env.ambient_light_energy = lerpf(0.18, 0.7, day)
	env.fog_light_color = env.background_color.lerp(Color.WHITE, 0.25)

# ---------- world: Nirmali bazaar slice ----------
func _build_world() -> void:
	var w := Node3D.new()
	w.name = "World"
	add_child(w)
	# ground (fields/earth) + main road through bazaar
	_box(w, Vector3(0, -0.25, 0), Vector3(260, 0.5, 260), Color(0.42, 0.55, 0.28), true)
	_box(w, Vector3(0, 0.02, 0), Vector3(9, 0.06, 170), Color(0.16, 0.16, 0.17))
	_box(w, Vector3(0, 0.02, 20), Vector3(120, 0.06, 7), Color(0.18, 0.18, 0.19))
	for i in range(-8, 9):
		_box(w, Vector3(0, 0.06, i * 9.0), Vector3(0.35, 0.02, 3.2), Color(0.95, 0.9, 0.6))
	_build_osm_roads(w)
	# shops both sides of main road
	var shop_names := ["चाय दुकान", "किराना स्टोर", "मोबाइल रिपेयर", "होटल निर्मली", "कपड़ा दुकान",
		"दवाई दुकान", "मिठाई भंडार", "साइकिल दुकान", "बैंक", "ढाबा"]
	var shop_cols := [Color(0.92, 0.55, 0.25), Color(0.25, 0.55, 0.85), Color(0.35, 0.75, 0.45),
		Color(0.9, 0.8, 0.45), Color(0.85, 0.4, 0.6), Color(0.9, 0.92, 0.95), Color(0.95, 0.65, 0.2),
		Color(0.5, 0.5, 0.55), Color(0.2, 0.35, 0.7), Color(0.75, 0.35, 0.25)]
	for i in shop_names.size():
		var side := 1.0 if i % 2 == 0 else -1.0
		var z := -40.0 + float(i / 2) * 17.0
		_build_shop(w, Vector3(side * 10.5, 0, z), side, shop_names[i], shop_cols[i])
	# houses behind shops + village lanes
	var rng := RandomNumberGenerator.new()
	rng.seed = 847452
	var house_cols := [Color(0.94, 0.85, 0.7), Color(0.85, 0.65, 0.5), Color(0.75, 0.82, 0.9),
		Color(0.92, 0.75, 0.75), Color(0.8, 0.88, 0.72), Color(0.96, 0.9, 0.8)]
	for i in 42:
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := side * rng.randf_range(20.0, 62.0)
		var z := rng.randf_range(-78.0, 78.0)
		if absf(z - 20.0) < 7.0:
			z += 14.0
		_build_house(w, Vector3(x, 0, z), house_cols[i % house_cols.size()], rng)
	# temple with shikhara
	var t := Node3D.new()
	t.position = Vector3(-17, 0, -52)
	w.add_child(t)
	_box(t, Vector3(0, 2.0, 0), Vector3(8, 4, 8), Color(0.96, 0.88, 0.72), true)
	_cone(t, Vector3(0, 7.2, 0), 3.4, 6.5, Color(0.95, 0.55, 0.18))
	_cone(t, Vector3(0, 11.2, 0), 0.5, 2.0, Color(1, 0.8, 0.2))
	_box(t, Vector3(0, 1.4, 4.05), Vector3(1.8, 2.8, 0.15), Color(0.3, 0.16, 0.08))
	_sign(t, Vector3(0, 4.7, 4.2), "शिव मंदिर", Color(1, 0.75, 0.3), 110)
	colliders.append(AABB(Vector3(-21, 0, -56), Vector3(8, 6, 8)))
	# school, hospital, police thana (bigger blocks, cross road)
	_build_public(w, Vector3(26, 0, 32), "सरकारी स्कूल", Color(0.95, 0.82, 0.5))
	_build_public(w, Vector3(-28, 0, 33), "अस्पताल", Color(0.94, 0.96, 0.97))
	_build_public(w, Vector3(27, 0, 8), "पुलिस थाना", Color(0.55, 0.62, 0.78))
	# pond / Chhath ghat
	_cyl(w, Vector3(-38, 0.08, -18), 13.0, 0.16, Color(0.15, 0.42, 0.62), 36)
	_cyl(w, Vector3(-38, 0.02, -18), 14.2, 0.08, Color(0.76, 0.68, 0.5), 36)
	_sign(w, Vector3(-38, 3.2, -4.5), "तालाब · छठ घाट", Color(0.7, 0.9, 1), 100)
	# fields
	for i in 6:
		var fx := 52.0 + float(i % 3) * 22.0
		var fz := -60.0 + float(i / 3) * 42.0
		_box(w, Vector3(fx, 0.05, fz), Vector3(19, 0.1, 34),
			Color(0.55, 0.72, 0.3) if i % 2 == 0 else Color(0.85, 0.72, 0.28))
	# trees + street lights
	for i in 70:
		var x := rng.randf_range(-85.0, 85.0)
		var z := rng.randf_range(-85.0, 85.0)
		if absf(x) < 7.0 or absf(z - 20.0) < 6.0:
			continue
		_build_tree(w, Vector3(x, 0, z), rng.randf_range(0.8, 1.5))
	for i in range(-4, 5):
		var side := 1.0 if i % 2 == 0 else -1.0
		_cyl(w, Vector3(side * 5.4, 2.6, i * 16.0), 0.09, 5.2, Color(0.3, 0.3, 0.32), 8)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side * 5.4, 5.3, i * 16.0)
		lamp.light_color = Color(1, 0.82, 0.55)
		lamp.light_energy = 0.9
		lamp.omni_range = 13.0
		w.add_child(lamp)
		_sphere(w, lamp.position, 0.22, Color(1, 0.88, 0.6))
	# welcome board
	_box(w, Vector3(6.2, 1.6, 58), Vector3(0.25, 3.2, 0.25), Color(0.4, 0.3, 0.2))
	_box(w, Vector3(-6.2, 1.6, 58), Vector3(0.25, 3.2, 0.25), Color(0.4, 0.3, 0.2))
	_box(w, Vector3(0, 3.6, 58), Vector3(13, 1.7, 0.25), Color(0.12, 0.35, 0.55))
	_sign(w, Vector3(0, 3.6, 58.2), "निर्मली 847452 · स्वागत है", Color.WHITE, 120)


func _build_osm_roads(w: Node) -> void:
	# Real OpenStreetMap roads of Nirmali (ODbL), centre 26.307N 86.574E, 1 unit = 20 m
	var path := "res://data/roads.json"
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return
	for road in data.get("roads", []):
		var pts: Array = road["pts"]
		var width := 2.2
		if road["type"] == "tertiary":
			width = 3.4
		elif road["type"] == "residential":
			width = 1.7
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var seg := _box(w, Vector3((a.x + b.x) * 0.5, 0.045, (a.y + b.y) * 0.5),
				Vector3(width, 0.05, a.distance_to(b) + width * 0.6), Color(0.23, 0.22, 0.21))
			seg.rotation.y = atan2(b.x - a.x, b.y - a.y)
	for line in data.get("railway", []):
		for i in range(line.size() - 1):
			var a := Vector2(line[i][0], line[i][1])
			var b := Vector2(line[i + 1][0], line[i + 1][1])
			var seg := _box(w, Vector3((a.x + b.x) * 0.5, 0.06, (a.y + b.y) * 0.5),
				Vector3(1.1, 0.07, a.distance_to(b)), Color(0.35, 0.3, 0.28))
			seg.rotation.y = atan2(b.x - a.x, b.y - a.y)

func _build_mission_marker() -> void:
	if marker:
		marker.queue_free()
	marker = Node3D.new()
	marker.position = marker_pos
	add_child(marker)
	var beam := _cyl(marker, Vector3(0, 3.0, 0), 0.55, 6.0, Color(1, 0.8, 0.2, 0.55), 20)
	var m := beam.mesh.material as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sign(marker, Vector3(0, 4.6, 0), "किराये का कमरा" if mission == 1 else "चाय दुकान", Color(1, 0.85, 0.3), 110)
	# landlord / chai wala NPC at marker
	var parts := _make_humanoid(Color(0.92, 0.8, 0.55) if mission == 1 else Color(0.9, 0.45, 0.2), Color(0.35, 0.3, 0.28))
	var root: Node3D = parts["root"]
	root.position = marker_pos + Vector3(-1.6, 0, 0)
	root.rotation.y = PI * 0.5
	add_child(root)

func _interact() -> void:
	if driving or player.global_position.distance_to(marker_pos) > 4.0:
		return
	if mission == 1:
		money -= 200
		mission = 2
		marker_pos = Vector3(7.5, 0, -40)
		_show_dialogue("मकान मालिक: आओ बेटा, कमरा तुम्हारा हुआ। किराया ₹200 मिल गया।\nअब बाज़ार में चाय दुकान वाले से मिलो, काम मिलेगा।")
		_build_mission_marker()
	elif mission == 2:
		money += 100
		mission = 3
		if marker:
			marker.queue_free()
			marker = null
		_show_dialogue("चाय वाला: अरे भैया, काम पर लग गए! ये लो ₹100।\nChapter 1 पूरा — अब निर्मली में घूमो, गाड़ी चलाओ।")

func _show_dialogue(text: String) -> void:
	dialogue_label.text = text
	dialogue_timer = 7.0

func _build_shop(w: Node, pos: Vector3, side: float, name_text: String, c: Color) -> void:
	var s := Node3D.new()
	s.position = pos
	w.add_child(s)
	_box(s, Vector3(0, 2.1, 0), Vector3(8, 4.2, 11), c, true)
	_box(s, Vector3(0, 4.45, 0), Vector3(8.7, 0.5, 11.7), Color(0.45, 0.3, 0.22))
	# shutter / opening facing road
	_box(s, Vector3(-side * 4.05, 1.5, 0), Vector3(0.15, 3.0, 6.5), Color(0.25, 0.2, 0.16))
	_box(s, Vector3(-side * 4.6, 3.35, 0), Vector3(1.6, 0.12, 8.5), c.darkened(0.35))  # awning
	var sign := _sign(s, Vector3(-side * 4.25, 3.95, 0), name_text, Color.WHITE, 92)
	sign.rotation_degrees.y = -side * 90.0
	colliders.append(AABB(pos + Vector3(-4, 0, -5.5), Vector3(8, 4.2, 11)))

func _build_house(w: Node, pos: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rng.randf_range(-0.25, 0.25)
	w.add_child(h)
	var floors := rng.randi_range(1, 2)
	var height := 3.1 * floors
	var bw := rng.randf_range(5.5, 8.5)
	var bd := rng.randf_range(5.5, 8.0)
	_box(h, Vector3(0, height * 0.5, 0), Vector3(bw, height, bd), c, true)
	_box(h, Vector3(0, height + 0.18, 0), Vector3(bw + 0.7, 0.36, bd + 0.7), Color(0.55, 0.38, 0.3))
	_box(h, Vector3(0, 1.15, bd * 0.5 + 0.06), Vector3(1.1, 2.3, 0.12), Color(0.35, 0.22, 0.14))
	for f in floors:
		for wx in [-bw * 0.28, bw * 0.28]:
			_box(h, Vector3(wx, 1.9 + f * 3.1, bd * 0.5 + 0.06), Vector3(1.0, 1.1, 0.1),
				Color(0.65, 0.82, 0.95), false, 0.25, 0.4)
	colliders.append(AABB(pos - Vector3(bw, 0, bd) * 0.5, Vector3(bw, height, bd)))

func _build_public(w: Node, pos: Vector3, name_text: String, c: Color) -> void:
	var b := Node3D.new()
	b.position = pos
	w.add_child(b)
	_box(b, Vector3(0, 3.0, 0), Vector3(17, 6, 11), c, true)
	_box(b, Vector3(0, 6.3, 0), Vector3(18, 0.6, 12), Color(0.5, 0.35, 0.28))
	_box(b, Vector3(0, 1.6, 5.56), Vector3(2.4, 3.2, 0.15), Color(0.3, 0.2, 0.14))
	for i in range(-3, 4):
		if i == 0:
			continue
		_box(b, Vector3(i * 2.3, 3.6, 5.56), Vector3(1.4, 1.5, 0.1), Color(0.62, 0.8, 0.94), false, 0.25, 0.4)
	_sign(b, Vector3(0, 5.2, 5.8), name_text, Color(0.15, 0.25, 0.6), 120)
	colliders.append(AABB(pos + Vector3(-8.5, 0, -5.5), Vector3(17, 6, 11)))

func _build_tree(w: Node, pos: Vector3, s: float) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * s
	w.add_child(t)
	_cyl(t, Vector3(0, 1.5, 0), 0.22, 3.0, Color(0.42, 0.3, 0.2), 8)
	_sphere(t, Vector3(0, 4.1, 0), 1.9, Color(0.22, 0.5, 0.22), Vector3(1, 0.85, 1))
	_sphere(t, Vector3(1.1, 3.4, 0.4), 1.25, Color(0.28, 0.56, 0.25))
	_sphere(t, Vector3(-1.0, 3.5, -0.5), 1.15, Color(0.19, 0.46, 0.2))

# ---------- humanoid (proportioned primitives, procedural anim) ----------
func _make_humanoid(shirt: Color, pants: Color, skin := Color(0.62, 0.42, 0.3)) -> Dictionary:
	var root := Node3D.new()
	var parts := {}
	# legs pivot at hip (y=0.95), total height ~1.75m
	for side_name in ["leg_l", "leg_r"]:
		var hip := Node3D.new()
		hip.position = Vector3(-0.11 if side_name == "leg_l" else 0.11, 0.95, 0)
		root.add_child(hip)
		_box(hip, Vector3(0, -0.42, 0), Vector3(0.17, 0.84, 0.2), pants)
		_box(hip, Vector3(0, -0.9, 0.06), Vector3(0.18, 0.1, 0.3), Color(0.15, 0.13, 0.12))  # shoe
		parts[side_name] = hip
	# torso + shirt
	_box(root, Vector3(0, 1.22, 0), Vector3(0.46, 0.58, 0.27), shirt)
	_box(root, Vector3(0, 0.96, 0), Vector3(0.44, 0.14, 0.26), pants)
	# arms pivot at shoulder
	for side_name in ["arm_l", "arm_r"]:
		var sh := Node3D.new()
		sh.position = Vector3(-0.31 if side_name == "arm_l" else 0.31, 1.46, 0)
		root.add_child(sh)
		_box(sh, Vector3(0, -0.16, 0), Vector3(0.14, 0.34, 0.16), shirt)
		_box(sh, Vector3(0, -0.5, 0), Vector3(0.12, 0.36, 0.14), skin)
		parts[side_name] = sh
	# neck + head + hair + simple face
	_cyl(root, Vector3(0, 1.56, 0), 0.07, 0.14, skin, 10)
	_sphere(root, Vector3(0, 1.74, 0), 0.145, skin, Vector3(0.92, 1.08, 0.98))
	_sphere(root, Vector3(0, 1.83, -0.02), 0.15, Color(0.08, 0.06, 0.05), Vector3(0.95, 0.72, 1.0))
	_box(root, Vector3(-0.055, 1.75, 0.135), Vector3(0.035, 0.035, 0.02), Color(0.05, 0.05, 0.05))
	_box(root, Vector3(0.055, 1.75, 0.135), Vector3(0.035, 0.035, 0.02), Color(0.05, 0.05, 0.05))
	parts["root"] = root
	return parts

func _animate_humanoid(parts: Dictionary, phase: float, amount: float) -> void:
	var s := sin(phase) * 0.65 * amount
	if parts.get("leg_l") == null:
		return
	(parts["leg_l"] as Node3D).rotation.x = s
	(parts["leg_r"] as Node3D).rotation.x = -s
	(parts["arm_l"] as Node3D).rotation.x = -s * 0.8
	(parts["arm_r"] as Node3D).rotation.x = s * 0.8
	if parts.get("shin_l"):
		(parts["shin_l"] as Node3D).rotation.x = -maxf(0.0, -sin(phase)) * 0.9 * amount
		(parts["shin_r"] as Node3D).rotation.x = -maxf(0.0, sin(phase)) * 0.9 * amount
	if parts.get("fore_l"):
		(parts["fore_l"] as Node3D).rotation.x = -0.25 * amount - maxf(0.0, sin(phase)) * 0.4 * amount
		(parts["fore_r"] as Node3D).rotation.x = -0.25 * amount - maxf(0.0, -sin(phase)) * 0.4 * amount
	(parts["root"] as Node3D).position.y = absf(cos(phase)) * 0.05 * amount

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 0.2, 34)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.9
	player.add_child(shape)
	if ResourceLoader.exists("res://assets/character.glb"):
		var scene: PackedScene = load("res://assets/character.glb")
		player_body = scene.instantiate()
		player_body.rotation.y = PI  # glTF faces -Z; our walk yaw expects +Z
		var wrap := Node3D.new()
		wrap.add_child(player_body)
		player.add_child(wrap)
		limbs = {"root": wrap}
		for part_name in ["leg_l", "leg_r", "arm_l", "arm_r", "shin_l", "shin_r", "fore_l", "fore_r"]:
			limbs[part_name] = player_body.find_child(part_name, true, false)
		player_body = wrap
	else:
		limbs = _make_humanoid(Color(0.16, 0.38, 0.78), Color(0.16, 0.18, 0.28))
		player_body = limbs["root"]
		player.add_child(player_body)
	add_child(player)
	cam_rig = Node3D.new()
	add_child(cam_rig)
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.far = 420.0
	cam_rig.add_child(camera)

func _build_npcs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var shirts := [Color(0.9, 0.45, 0.2), Color(0.3, 0.7, 0.4), Color(0.92, 0.85, 0.6),
		Color(0.75, 0.3, 0.5), Color(0.35, 0.5, 0.9), Color(0.9, 0.9, 0.9)]
	for i in 14:
		var parts := _make_humanoid(shirts[i % shirts.size()], Color(0.3, 0.28, 0.32))
		var root: Node3D = parts["root"]
		var lane_x := -3.4 if i % 2 == 0 else 3.4
		root.position = Vector3(lane_x + rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-55.0, 55.0))
		add_child(root)
		npcs.append({"parts": parts, "root": root, "dir": 1.0 if i % 2 == 0 else -1.0,
			"speed": rng.randf_range(1.1, 1.9), "phase": rng.randf_range(0.0, 6.0)})

# ---------- car ----------
func _build_car(pos: Vector3) -> void:
	car = Node3D.new()
	car.position = pos
	car.rotation.y = PI  # face -Z travel direction of road
	add_child(car)
	var paint := Color(0.72, 0.1, 0.12)
	_box(car, Vector3(0, 0.52, 0), Vector3(1.78, 0.62, 4.3), paint, false, 0.32, 0.55)
	_box(car, Vector3(0, 0.86, 1.55), Vector3(1.7, 0.28, 1.0), paint, false, 0.32, 0.55)  # bonnet slope block
	_box(car, Vector3(0, 1.08, -0.25), Vector3(1.6, 0.58, 2.1), Color(0.12, 0.18, 0.26), false, 0.15, 0.6)  # glass cabin
	_box(car, Vector3(0, 1.42, -0.25), Vector3(1.66, 0.1, 2.2), paint, false, 0.32, 0.55)  # roof
	_box(car, Vector3(0, 0.34, 2.16), Vector3(1.8, 0.3, 0.12), Color(0.1, 0.1, 0.11))  # bumper
	_box(car, Vector3(0, 0.34, -2.16), Vector3(1.8, 0.3, 0.12), Color(0.1, 0.1, 0.11))
	for sx in [-0.62, 0.62]:
		_box(car, Vector3(sx, 0.68, 2.14), Vector3(0.42, 0.18, 0.08), Color(1, 0.92, 0.65), false, 0.2)
		_box(car, Vector3(sx, 0.68, -2.14), Vector3(0.42, 0.16, 0.08), Color(0.85, 0.1, 0.12), false, 0.2)
		var head := SpotLight3D.new()
		head.position = Vector3(sx, 0.7, 2.2)
		head.rotation_degrees = Vector3(-6, 180, 0)
		head.light_color = Color(1, 0.9, 0.7)
		head.light_energy = 2.2
		head.spot_range = 26.0
		head.spot_angle = 32.0
		car.add_child(head)
	for wx in [-0.82, 0.82]:
		for wz in [-1.42, 1.42]:
			var wheel := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.36
			mesh.bottom_radius = 0.36
			mesh.height = 0.26
			mesh.radial_segments = 20
			mesh.material = _mat(Color(0.07, 0.07, 0.08), 0.9)
			wheel.mesh = mesh
			wheel.position = Vector3(wx, 0.36, wz)
			wheel.rotation_degrees.z = 90.0
			car.add_child(wheel)
			car_wheels.append(wheel)

# ---------- HUD ----------
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var font: Font = null
	if ResourceLoader.exists(FONT_PATH):
		var fv := FontVariation.new()
		fv.base_font = load(FONT_PATH)
		if ResourceLoader.exists("res://fonts/NotoSans-Regular.ttf"):
			fv.fallbacks = [load("res://fonts/NotoSans-Regular.ttf")]
		font = fv
	hud_label = Label.new()
	hud_label.position = Vector2(18, 14)
	hud_label.add_theme_font_size_override("font_size", 26)
	hud_label.add_theme_color_override("font_color", Color.WHITE)
	hud_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	hud_label.add_theme_constant_override("shadow_offset_x", 2)
	hud_label.add_theme_constant_override("shadow_offset_y", 2)
	if font:
		hud_label.add_theme_font_override("font", font)
	layer.add_child(hud_label)
	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.position = Vector2(-260, -90)
	prompt_label.size = Vector2(520, 44)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 28)
	prompt_label.add_theme_color_override("font_color", Color(1, 0.92, 0.55))
	prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	if font:
		prompt_label.add_theme_font_override("font", font)
	layer.add_child(prompt_label)
	mission_label = Label.new()
	mission_label.position = Vector2(18, 118)
	mission_label.add_theme_font_size_override("font_size", 27)
	mission_label.add_theme_color_override("font_color", Color(1, 0.88, 0.45))
	mission_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	if font:
		mission_label.add_theme_font_override("font", font)
	layer.add_child(mission_label)
	dialogue_label = Label.new()
	dialogue_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_label.position = Vector2(-430, -210)
	dialogue_label.size = Vector2(860, 110)
	dialogue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_label.add_theme_font_size_override("font_size", 27)
	dialogue_label.add_theme_color_override("font_color", Color.WHITE)
	dialogue_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	if font:
		dialogue_label.add_theme_font_override("font", font)
	layer.add_child(dialogue_label)

func _clock_text() -> String:
	var mins := int(time_of_day * 24.0 * 60.0)
	return "%02d:%02d" % [mins / 60, mins % 60]

# ---------- input / loop ----------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.0032
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.0028, -1.15, 0.45)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.keycode == KEY_E:
			_toggle_car()
		if event.keycode == KEY_F:
			_interact()
		if event.keycode == KEY_T:
			time_of_day = fmod(time_of_day + 0.125, 1.0)  # skip 3 hours

func _toggle_car() -> void:
	if driving:
		driving = false
		car_speed = 0.0
		player.visible = true
		player.global_position = car.global_position + car.global_transform.basis.x * 1.8 + Vector3(0, 0.2, 0)
	elif player.global_position.distance_to(car.global_position) < 3.6:
		driving = true
		player.visible = false

func _physics_process(delta: float) -> void:
	_update_sun(delta)
	if driving:
		_drive(delta)
	else:
		_walk(delta)
	_update_npcs(delta)
	_update_camera(delta)
	if dialogue_timer > 0.0:
		dialogue_timer -= delta
		if dialogue_timer <= 0.0:
			dialogue_label.text = ""
	if marker:
		marker.rotation.y += delta * 0.8
	_update_hud()

func _walk(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0
	var running := Input.is_key_pressed(KEY_SHIFT)
	var speed := 7.2 if running else 3.6
	var move := Vector3.ZERO
	if input_dir.length() > 0.01:
		input_dir = input_dir.normalized()
		var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		move = (right * input_dir.x - fwd * input_dir.y)
		if move.length() > 0.01:
			move = move.normalized()
			var target_yaw := atan2(move.x, move.z)
			player_body.rotation.y = lerp_angle(player_body.rotation.y, target_yaw, delta * 10.0)
		walk_phase += delta * (11.0 if running else 7.5)
		_animate_humanoid(limbs, walk_phase, 1.15 if running else 0.85)
	else:
		_animate_humanoid(limbs, walk_phase, 0.0)
	if player.is_on_floor():
		vel_y = -0.5
		if Input.is_key_pressed(KEY_SPACE):
			vel_y = 6.2
	else:
		vel_y -= 16.0 * delta
	player.velocity = Vector3(move.x * speed, vel_y, move.z * speed)
	player.move_and_slide()
	player.position.x = clampf(player.position.x, -95.0, 95.0)
	player.position.z = clampf(player.position.z, -95.0, 95.0)

func _drive(delta: float) -> void:
	var throttle := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		throttle += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		throttle -= 1.0
	var steer_in := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer_in += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer_in -= 1.0
	car_steer = lerpf(car_steer, steer_in * 0.55, delta * 7.0)
	if throttle != 0.0:
		car_speed += throttle * 11.0 * delta
	else:
		car_speed = move_toward(car_speed, 0.0, 7.0 * delta)
	if Input.is_key_pressed(KEY_SPACE):
		car_speed = move_toward(car_speed, 0.0, 26.0 * delta)
	car_speed = clampf(car_speed, -9.0, 27.0)
	if absf(car_speed) > 0.05:
		car.rotation.y += car_steer * clampf(car_speed / 9.0, -1.6, 1.6) * delta
	var fwd := car.global_transform.basis.z  # car nose is +Z in this build
	var next := car.global_position + fwd * car_speed * delta
	next.x = clampf(next.x, -95.0, 95.0)
	next.z = clampf(next.z, -95.0, 95.0)
	# simple building blocking for the car
	var blocked := false
	for aabb in colliders:
		if aabb.grow(0.9).has_point(Vector3(next.x, 0.8, next.z)):
			blocked = true
			break
	if blocked:
		car_speed *= 0.25
	else:
		car.global_position = next
	for wheel in car_wheels:
		(wheel as MeshInstance3D).rotate_object_local(Vector3.UP, car_speed * delta / 0.36)
	player.global_position = car.global_position

func _update_npcs(delta: float) -> void:
	for n in npcs:
		var root: Node3D = n["root"]
		n["phase"] = float(n["phase"]) + delta * 7.0
		root.position.z += float(n["dir"]) * float(n["speed"]) * delta
		if root.position.z > 62.0:
			n["dir"] = -1.0
		elif root.position.z < -62.0:
			n["dir"] = 1.0
		root.rotation.y = 0.0 if float(n["dir"]) > 0.0 else PI
		_animate_humanoid(n["parts"], float(n["phase"]), 0.8)

func _update_camera(delta: float) -> void:
	var target := car.global_position + Vector3(0, 1.4, 0) if driving else player.global_position + Vector3(0, 1.65, 0)
	if driving:
		cam_yaw = lerp_angle(cam_yaw, car.rotation.y + PI, delta * 2.2)
	var dist := 9.5 if driving else 6.2
	var offset := Vector3(sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch) + 0.32, cos(cam_yaw) * cos(cam_pitch)) * dist
	cam_rig.global_position = target
	camera.global_position = target + offset
	camera.look_at(target + Vector3(0, 0.25, 0), Vector3.UP)

func _update_hud() -> void:
	var mode := "गाड़ी चला रहे हो - %d km/h" % int(absf(car_speed) * 3.6) if driving else "पैदल"
	hud_label.text = "निर्मली - From Zero to Empire\n₹%d   समय %s   %s\nWASD चलो - Shift दौड़ो - Space कूदो - E गाड़ी - T समय बदलो" % [money, _clock_text(), mode]
	mission_label.text = "Mission: किराये का कमरा ढूँढो (पीला निशान)" if mission == 1 else ("Mission: चाय दुकान वाले से मिलो" if mission == 2 else "Chapter 1 पूरा! निर्मली घूमो")
	if not driving and mission < 3 and player.global_position.distance_to(marker_pos) < 4.0:
		prompt_label.text = "F दबाओ — बात करो"
	elif driving:
		prompt_label.text = "E दबाओ — गाड़ी से उतरो"
	elif player.global_position.distance_to(car.global_position) < 3.6:
		prompt_label.text = "E दबाओ - गाड़ी में बैठो"
	else:
		prompt_label.text = ""

func _process(_delta: float) -> void:
	frames += 1
	if screenshot_mode and frames == 90:
		# pose for proof shot: player near car on bazaar street, morning light
		time_of_day = 0.36
		player.global_position = Vector3(8.0, 0.2, 38.0)
		player_body.rotation.y = 2.5
		cam_yaw = -2.5
		cam_pitch = -0.24
	if screenshot_mode and frames == 110:
		var img := get_viewport().get_texture().get_image()
		var path := OS.get_user_data_dir() + "/nirmali-godot-screenshot.png"
		img.save_png(path)
		print("SCREENSHOT_SAVED:", path, " size:", img.get_size())
		get_tree().quit()
	if screenshot_mode and frames > 600:
		print("SCREENSHOT_TIMEOUT")
		get_tree().quit()
