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
var traffic: Array = []
var audio_players := {}
var voice_cooldown := 0.0
var interior_pos := Vector3.ZERO
var inside := false
var shop_owned := false
var delivery_box: Node3D
var screenshot_mode := false

func _ready() -> void:
	screenshot_mode = "--screenshot" in OS.get_cmdline_user_args() or "--screenshot" in OS.get_cmdline_args()
	_build_environment()
	_build_world()
	_build_player()
	_build_car(Vector3(3.1, 0, 13))
	_build_npcs()
	_build_traffic()
	_build_interiors()
	_build_audio()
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

var _tex_cache := {}
var _model_cache := {}
func _mat_tex(tex_name: String, tint := Color.WHITE, scale_uv := 0.22, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var path := "res://assets/textures/" + tex_name + ".png"
	if not _tex_cache.has(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		_tex_cache[path] = ImageTexture.create_from_image(img) if img else null
	if _tex_cache[path]:
		m.albedo_texture = _tex_cache[path]
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(scale_uv, scale_uv, scale_uv)
	return m

func _box_tex(parent: Node, pos: Vector3, size: Vector3, tex_name: String, tint := Color.WHITE, collide := false, scale_uv := 0.22) -> MeshInstance3D:
	var mi := _box(parent, pos, size, tint, collide)
	(mi.mesh as BoxMesh).material = _mat_tex(tex_name, tint, scale_uv)
	return mi

## Free CC0 model from Mint.gg (see assets/LICENSES.md). Models are normalised
## to 1.9 m longest axis, centred origin; scale/offset to real size here.
func _load_model(parent: Node, model_name: String, pos: Vector3, target_height: float, rot_y := 0.0) -> Node3D:
	var path := "res://assets/models/" + model_name + ".glb"
	var inst: Node3D
	if _model_cache.has(model_name):
		inst = (_model_cache[model_name] as Node3D).duplicate()
	else:
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			return null
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_buffer(bytes, "", state) != OK:
			return null
		inst = doc.generate_scene(state)
		_model_cache[model_name] = inst.duplicate()
	var wrap := Node3D.new()
	wrap.position = pos
	wrap.rotation.y = rot_y
	var k := target_height / 1.9
	inst.scale = Vector3.ONE * k
	inst.position.y = target_height * 0.5
	wrap.add_child(inst)
	parent.add_child(wrap)
	return wrap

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
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.38, 0.78)
	sky_mat.sky_horizon_color = Color(0.74, 0.84, 0.94)
	sky_mat.ground_bottom_color = Color(0.24, 0.3, 0.2)
	sky_mat.ground_horizon_color = Color(0.74, 0.82, 0.9)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.06
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.92)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.14
	env.adjustment_contrast = 1.05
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
	sun.light_energy = lerpf(0.05, 1.45, day)
	sun.light_color = Color(1, 0.62, 0.38).lerp(Color(1, 0.96, 0.9), clampf(elev * 2.2, 0.0, 1.0))
	env.background_energy_multiplier = lerpf(0.06, 1.0, day)
	env.ambient_light_energy = lerpf(0.22, 0.85, day)
	env.fog_light_color = Color(0.05, 0.07, 0.14).lerp(Color(0.78, 0.85, 0.94), day)

# ---------- world: Nirmali bazaar slice ----------
func _build_world() -> void:
	var w := Node3D.new()
	w.name = "World"
	add_child(w)
	# ground (fields/earth) textured
	_box_tex(w, Vector3(0, -0.25, 0), Vector3(280, 0.5, 280), "ground", Color(1.05, 1.05, 0.95), true, 0.045)
	# Madhepur-Majari Road: paschim mein uttar-dakshin (asal layout, Vikash ke map se)
	_box_tex(w, Vector3(-52, 0.02, -18), Vector3(8, 0.06, 150), "asphalt", Color.WHITE, false, 0.42)
	# bazaar main street (Kewat Tola purab taraf)
	_box_tex(w, Vector3(0, 0.02, 0), Vector3(9, 0.06, 170), "asphalt", Color.WHITE, false, 0.42)
	_box_tex(w, Vector3(-6, 0.015, 20), Vector3(104, 0.05, 7), "asphalt", Color(0.96, 0.96, 0.96), false, 0.42)
	# footpath dono taraf
	_box_tex(w, Vector3(-5.6, 0.05, 0), Vector3(1.8, 0.1, 170), "concrete", Color.WHITE, false, 0.3)
	_box_tex(w, Vector3(5.6, 0.05, 0), Vector3(1.8, 0.1, 170), "concrete", Color.WHITE, false, 0.3)
	for i in range(-8, 9):
		_box(w, Vector3(0, 0.06, i * 9.0), Vector3(0.35, 0.02, 3.2), Color(0.95, 0.9, 0.6))
	_build_real_layout(w)
	_build_osm_roads(w)
	# shops both sides of main road
	var shop_names := ["चाय दुकान", "भाग्य लक्ष्मी ट्रेडर्स", "नाहर ट्रेडर्स", "श्री राम होटल", "गुड लक स्टोर",
		"सीएनजी स्टोर", "माँ सोनिया टेलीकॉम", "चंद इलेक्ट्रॉनिक", "ज़किया मनिहारा स्टोर", "वंश फैमिली रेस्टोरेंट"]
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
	_build_public(w, Vector3(-34, 0, -34), "हरारी हाई स्कूल", Color(0.95, 0.82, 0.5))
	_build_public(w, Vector3(-28, 0, 33), "अस्पताल", Color(0.94, 0.96, 0.97))
	_build_public(w, Vector3(27, 0, 8), "पुलिस थाना", Color(0.55, 0.62, 0.78))
	# pond / Chhath ghat
	_cyl(w, Vector3(-38, 0.08, -18), 13.0, 0.16, Color(0.12, 0.4, 0.62), 36)
	_cyl(w, Vector3(-38, 0.02, -18), 14.2, 0.08, Color(0.76, 0.68, 0.5), 36)
	_sign(w, Vector3(-38, 3.2, -4.5), "तालाब · छठ घाट", Color(0.7, 0.9, 1), 100)
	# fields
	for i in 6:
		var fx := 52.0 + float(i % 3) * 22.0
		var fz := -60.0 + float(i / 3) * 42.0
		_box_tex(w, Vector3(fx, 0.05, fz), Vector3(19, 0.1, 34), "field",
			Color.WHITE if i % 2 == 0 else Color(1.25, 1.05, 0.55), false, 0.09)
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


# ---------- asal Nirmali layout (Vikash ke map screenshot + OSM reference) ----------
# Paschim: Madhepur-Majari Road | Uttar-purab diagonal: Nirmali-Mahua Road
# Beech-purab: Kewat Tola | Dakshin: railway station + line | Purab: nadi
func _road_seg(w: Node, a: Vector2, b: Vector2, width: float, tex := "asphalt") -> void:
	var seg := _box_tex(w, Vector3((a.x + b.x) * 0.5, 0.03, (a.y + b.y) * 0.5),
		Vector3(width, 0.06, a.distance_to(b) + width * 0.5), tex, Color.WHITE, false, 0.42)
	seg.rotation.y = atan2(b.x - a.x, b.y - a.y)

func _build_real_layout(w: Node) -> void:
	# Nirmali-Mahua Road diagonal (uttar-paschim se dakshin-purab, bazaar se judti hai)
	_road_seg(w, Vector2(-46, -96), Vector2(38, -34), 7.5)
	_road_seg(w, Vector2(38, -34), Vector2(46, 6), 7.0)
	# dakshin wali sadak (station ke neeche, Madhepur-Majari se judti hai)
	_road_seg(w, Vector2(-52, 44), Vector2(-30, 68), 7.0)
	_road_seg(w, Vector2(-30, 68), Vector2(44, 74), 7.0)
	_road_seg(w, Vector2(44, 74), Vector2(46, 96), 7.0)
	# Kewat Tola ki galiyan (beech-purab)
	for gx in [14.0, 26.0, 38.0]:
		_road_seg(w, Vector2(gx, -30), Vector2(gx, 34), 3.6)
	for gz in [-22.0, -6.0, 10.0, 26.0]:
		_road_seg(w, Vector2(6, gz), Vector2(44, gz), 3.6)
	_sign(w, Vector3(26, 5.4, 2), "केवट टोला", Color(1, 0.9, 0.55), 150)
	_sign(w, Vector3(-47.5, 4.6, -60), "मधेपुर-मझारी रोड", Color.WHITE, 105).rotation_degrees.y = 90.0
	var mahua_sign := _sign(w, Vector3(2, 4.6, -66), "निर्मली-महुआ रोड", Color.WHITE, 105)
	mahua_sign.rotation_degrees.y = 53.0
	# railway line purab-paschim (dakshin) + station
	_box_tex(w, Vector3(0, 0.07, 52), Vector3(230, 0.14, 4.6), "concrete", Color(0.82, 0.8, 0.76), false, 0.2)
	for rz in [50.9, 53.1]:
		_box(w, Vector3(0, 0.22, rz), Vector3(230, 0.14, 0.16), Color(0.62, 0.64, 0.68), false, 0.3, 0.85)
	for i in range(-28, 29):
		_box(w, Vector3(i * 4.0, 0.16, 52), Vector3(0.5, 0.08, 3.4), Color(0.36, 0.28, 0.2))
	# platform + station building
	_box_tex(w, Vector3(-2, 0.45, 47.2), Vector3(46, 0.9, 4.4), "concrete", Color.WHITE, true, 0.3)
	var st := Node3D.new()
	st.position = Vector3(-2, 0, 41.5)
	w.add_child(st)
	_box_tex(st, Vector3(0, 2.4, 0), Vector3(20, 4.8, 7), "plaster", Color(0.96, 0.9, 0.78), true, 0.22)
	_box_tex(st, Vector3(0, 5.15, 0), Vector3(22, 0.55, 9.5), "tin", Color(0.62, 0.5, 0.46), false, 0.3)
	for i in range(-3, 4):
		_box(st, Vector3(i * 2.7, 1.5, 3.56), Vector3(1.7, 3.0, 0.14), Color(0.24, 0.18, 0.14))
	_sign(st, Vector3(0, 4.1, 3.75), "निर्मली रेलवे स्टेशन", Color(0.16, 0.3, 0.72), 128)
	colliders.append(AABB(Vector3(-12, 0, 38), Vector3(20, 5, 7)))
	# khadi train (2 dabbe)
	for ci in 2:
		var cx := -16.0 + ci * 21.0
		_box(w, Vector3(cx, 2.15, 52), Vector3(19, 3.1, 3.1), Color(0.16, 0.34, 0.66), true, 0.4, 0.35)
		_box(w, Vector3(cx, 1.05, 52), Vector3(19, 0.9, 3.15), Color(0.78, 0.22, 0.18), false, 0.45, 0.3)
		_box(w, Vector3(cx, 3.95, 52), Vector3(19.2, 0.5, 3.3), Color(0.55, 0.57, 0.6), false, 0.5, 0.4)
		for wi in range(-4, 5):
			_box(w, Vector3(cx + wi * 2.0, 2.75, 53.6), Vector3(1.25, 1.05, 0.08), Color(0.62, 0.8, 0.94), false, 0.18, 0.55)
	# Hanuman Temple (station ke purab, line ke dakshin)
	var ht := Node3D.new()
	ht.position = Vector3(24, 0, 62)
	w.add_child(ht)
	_box_tex(ht, Vector3(0, 2.0, 0), Vector3(8, 4, 8), "plaster", Color(0.98, 0.9, 0.76), true, 0.24)
	_cone(ht, Vector3(0, 7.4, 0), 3.5, 6.8, Color(0.94, 0.5, 0.16))
	_cone(ht, Vector3(0, 11.6, 0), 0.5, 2.0, Color(1, 0.8, 0.2))
	_box(ht, Vector3(0, 1.4, -4.05), Vector3(1.9, 2.8, 0.15), Color(0.32, 0.17, 0.09))
	_sign(ht, Vector3(0, 4.7, -4.25), "हनुमान मंदिर", Color(1, 0.72, 0.28), 118).rotation_degrees.y = 180.0
	colliders.append(AABB(Vector3(20, 0, 58), Vector3(8, 6, 8)))
	# Chemistry Adda (talab ke paas, beech-paschim)
	_build_public(w, Vector3(-24, 0, -8), "केमिस्ट्री अड्डा", Color(0.9, 0.86, 0.96))
	# Indian Oil petrol pump (dakshin-purab)
	var pp := Node3D.new()
	pp.position = Vector3(52, 0, 82)
	w.add_child(pp)
	_box_tex(pp, Vector3(0, 0.06, 0), Vector3(18, 0.12, 14), "concrete", Color.WHITE, false, 0.28)
	for px in [-6.0, 6.0]:
		_cyl(pp, Vector3(px, 2.6, 0), 0.28, 5.2, Color(0.85, 0.86, 0.88), 10)
	_box(pp, Vector3(0, 5.5, 0), Vector3(16, 0.7, 11), Color(0.92, 0.94, 0.96), false, 0.4, 0.3)
	_box(pp, Vector3(0, 5.95, 0), Vector3(16.2, 0.35, 11.2), Color(0.9, 0.42, 0.1))
	for px in [-3.4, 3.4]:
		_box(pp, Vector3(px, 0.85, 0), Vector3(1.1, 1.7, 0.8), Color(0.92, 0.45, 0.12), true)
	_sign(pp, Vector3(0, 7.3, 0), "इंडियन ऑयल पेट्रोल पंप", Color(1, 0.62, 0.2), 118)
	# purab mein nadi (wavy strip)
	for i in range(-6, 7):
		var rx := 92.0 + sin(float(i) * 0.9) * 5.0
		var seg := _cyl(w, Vector3(rx, 0.05, i * 17.0), 8.5, 0.1, Color(0.13, 0.42, 0.6), 24)
		(seg.mesh as CylinderMesh).material = _mat(Color(0.13, 0.42, 0.6), 0.12, 0.35)
	_sign(w, Vector3(80, 4.0, -20), "नदी", Color(0.65, 0.88, 1), 130)
	# aur talab (uttar-purab + station ke dakshin-paschim, map jaise)
	for pond in [[58.0, -52.0, 9.0], [66.0, -38.0, 6.5], [-30.0, 62.0, 10.0], [58.0, 34.0, 5.0], [-16.0, -44.0, 5.5]]:
		var pw := _cyl(w, Vector3(pond[0], 0.07, pond[1]), pond[2], 0.14, Color(0.14, 0.42, 0.62), 30)
		(pw.mesh as CylinderMesh).material = _mat(Color(0.14, 0.42, 0.62), 0.12, 0.35)
		_cyl(w, Vector3(pond[0], 0.02, pond[1]), pond[2] + 1.2, 0.07, Color(0.74, 0.66, 0.5), 30)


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
	var labels := {1: "किराये का कमरा", 2: "चाय दुकान", 3: "सामान उठाओ", 4: "स्टेशन पहुँचाओ", 5: "दुकान खरीदो ₹700"}
	_sign(marker, Vector3(0, 4.6, 0), labels.get(mission, ""), Color(1, 0.85, 0.3), 110)
	# landlord / chai wala NPC at marker (free CC0 model)
	var npc_model := "indian-man-in-kurta" if mission in [1, 5] else "indian-old-man-in-dhoti"
	if not _load_model(self, npc_model, marker_pos + Vector3(-1.6, 0, 0), 1.72, PI * 0.5):
		var parts := _make_humanoid(Color(0.92, 0.8, 0.55), Color(0.35, 0.3, 0.28))
		(parts["root"] as Node3D).position = marker_pos + Vector3(-1.6, 0, 0)
		add_child(parts["root"])

func _interact() -> void:
	if driving:
		return
	# interior darwaze: chai dukaan (7.5,-40) <-> andar (30,-36); kamra (13,44) <-> (24,40)
	if player.global_position.distance_to(Vector3(7.5, 0, -40)) < 3.2 and mission >= 3:
		player.global_position = Vector3(30, 0.3, -35.6)
		_show_dialogue("चाय दुकान के अंदर आ गए। बाहर निकलने के लिए दरवाज़े पर F दबाओ।")
		return
	if player.global_position.distance_to(Vector3(30, 0, -35.6)) < 3.2:
		player.global_position = Vector3(7.5, 0.3, -40)
		return
	if player.global_position.distance_to(Vector3(13, 0, 44)) < 3.2 and mission >= 2:
		player.global_position = Vector3(24, 0.3, 48.4)
		_show_dialogue("ये तुम्हारा किराये का कमरा है। बिस्तर, मेज़, अलमारी सब है।")
		return
	if player.global_position.distance_to(Vector3(24, 0, 48.4)) < 3.2:
		player.global_position = Vector3(13, 0.3, 44)
		return
	if player.global_position.distance_to(marker_pos) > 4.5:
		return
	if mission == 1:
		money -= 200
		mission = 2
		marker_pos = Vector3(7.5, 0, -40)
		_play_voice("landlord")
		_show_dialogue("मकान मालिक: आओ बेटा, कमरा तुम्हारा हुआ। किराया ₹200 मिल गया।\nअब बाज़ार में चाय दुकान वाले से मिलो, काम मिलेगा।")
		_build_mission_marker()
	elif mission == 2:
		money += 100
		mission = 3
		marker_pos = Vector3(7.5, 0, -34)
		_play_voice("chaiwala")
		_show_dialogue("चाय वाला: अरे भैया, काम पर लग गए! ये लो ₹100।\nअब ये सामान उठाओ और स्टेशन पहुँचाओ।")
		_build_mission_marker()
	elif mission == 3:
		mission = 4
		marker_pos = Vector3(-2, 0, 44)
		_play_voice("delivery")
		delivery_box = _box(self, Vector3(0, 2.1, 0), Vector3(0.55, 0.45, 0.55), Color(0.72, 0.55, 0.35))
		_show_dialogue("सामान उठा लिया। अब निर्मली स्टेशन पहुँचाओ (पीला निशान)।")
		_build_mission_marker()
	elif mission == 4:
		money += 300
		mission = 5
		marker_pos = Vector3(7.5, 0, -23)
		if delivery_box:
			delivery_box.queue_free()
			delivery_box = null
		_show_dialogue("डिलीवरी हो गई! ₹300 मिले।\nअब ₹700 जमा करके अपनी दुकान खरीदो — Chapter 2 शुरू!")
		_build_mission_marker()
	elif mission == 5:
		if money >= 700:
			money -= 700
			shop_owned = true
			mission = 6
			if marker:
				marker.queue_free()
				marker = null
			_play_voice("shopbuy")
			_show_dialogue("बधाई हो! ये दुकान अब तुम्हारी हुई।\nChapter 2 पूरा — From Zero to Empire का सफ़र जारी है!")
		else:
			_show_dialogue("दुकान के लिए ₹700 चाहिए, तुम्हारे पास ₹%d हैं।\nगाड़ी चलाओ, घूमो, और काम करके पैसे जमा करो।" % money)

func _show_dialogue(text: String) -> void:
	dialogue_label.text = text
	dialogue_timer = 7.0

func _build_shop(w: Node, pos: Vector3, side: float, name_text: String, c: Color) -> void:
	var s := Node3D.new()
	s.position = pos
	w.add_child(s)
	_box_tex(s, Vector3(0, 2.1, 0), Vector3(8, 4.2, 11), "plaster", c.lightened(0.35), true, 0.5)
	_box_tex(s, Vector3(0, 4.45, 0), Vector3(8.7, 0.5, 11.7), "tin", Color(0.75, 0.62, 0.55), false, 0.3)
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
	var wall_tex := "brick" if rng.randf() < 0.4 else "plaster"
	_box_tex(h, Vector3(0, height * 0.5, 0), Vector3(bw, height, bd), wall_tex,
		Color.WHITE if wall_tex == "brick" else c, true, 0.26)
	_box_tex(h, Vector3(0, height + 0.18, 0), Vector3(bw + 0.7, 0.36, bd + 0.7), "tin",
		Color(0.8, 0.7, 0.62), false, 0.32)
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
	_box_tex(b, Vector3(0, 3.0, 0), Vector3(17, 6, 11), "plaster", c, true, 0.2)
	_box_tex(b, Vector3(0, 6.3, 0), Vector3(18, 0.6, 12), "tin", Color(0.78, 0.66, 0.58), false, 0.3)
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
	_cyl(t, Vector3(0, 1.6, 0), 0.24, 3.2, Color(0.4, 0.29, 0.19), 9)
	_cyl(t, Vector3(0.5, 2.9, 0.2), 0.1, 1.6, Color(0.4, 0.29, 0.19), 7).rotation_degrees.z = -32.0
	_cyl(t, Vector3(-0.5, 3.0, -0.2), 0.1, 1.5, Color(0.4, 0.29, 0.19), 7).rotation_degrees.z = 30.0
	for blob in [[Vector3(0, 4.4, 0), 2.0], [Vector3(1.25, 3.6, 0.45), 1.35], [Vector3(-1.15, 3.75, -0.55), 1.25],
			[Vector3(0.4, 3.5, -1.1), 1.1], [Vector3(-0.45, 3.45, 1.05), 1.05]]:
		var sp := _sphere(t, blob[0], blob[1], Color.WHITE, Vector3(1, 0.86, 1))
		(sp.mesh as SphereMesh).material = _mat_tex("foliage", Color(0.92, 1.0, 0.9), 0.55)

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
	var hero := _load_model(player, "realistic-young-indian-man", Vector3.ZERO, 1.76)
	if hero:
		player_body = hero
		limbs = {"root": hero}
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
	var models := ["realistic-young-indian-woman", "woman-in-traditional-sari", "indian-man-in-kurta",
		"indian-old-man-in-dhoti", "indian-old-woman-in-sari", "indian-boy-character",
		"indian-girl-character", "realistic-young-indian-man"]
	var heights := [1.66, 1.64, 1.72, 1.68, 1.58, 1.32, 1.3, 1.74]
	for i in 16:
		var mi := i % models.size()
		var lane_x := -3.4 if i % 2 == 0 else 3.4
		var pos := Vector3(lane_x + rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-55.0, 42.0))
		var root := _load_model(self, models[mi], pos, heights[mi])
		if root == null:
			continue
		npcs.append({"parts": {"root": root}, "root": root, "dir": 1.0 if i % 2 == 0 else -1.0,
			"speed": rng.randf_range(1.0, 1.8), "phase": rng.randf_range(0.0, 6.0)})
	# police officer thana ke saamne khada
	_load_model(self, "indian-police-officer", Vector3(24, 0, 14.5), 1.74, PI)
	# station par khade log
	_load_model(self, "woman-in-traditional-sari", Vector3(6, 0.9, 47.2), 1.64, PI)
	_load_model(self, "indian-man-in-kurta", Vector3(-9, 0.9, 47.2), 1.72, PI)

# ---------- car ----------
func _build_car(pos: Vector3) -> void:
	car = Node3D.new()
	car.position = pos
	car.rotation.y = PI  # face -Z travel direction of road
	add_child(car)
	# free CC0 realistic car model (Mint.gg), length ~4.35 m
	var car_model := _load_model(car, "realistic-modern-car", Vector3.ZERO, 1.42)
	if car_model:
		# model normalised 1.9 long / 0.61 high: scale by height already, widen check via length
		car_model.scale = Vector3.ONE * (4.35 / 1.9) / (1.42 / 1.9)
	else:
		_box(car, Vector3(0, 0.52, 0), Vector3(1.78, 0.62, 4.3), Color(0.72, 0.1, 0.12), false, 0.32, 0.55)
	for sx in [-0.62, 0.62]:
		var head := SpotLight3D.new()
		head.position = Vector3(sx, 0.7, 2.2)
		head.rotation_degrees = Vector3(-6, 180, 0)
		head.light_color = Color(1, 0.9, 0.7)
		head.light_energy = 2.2
		head.spot_range = 26.0
		head.spot_angle = 32.0
		car.add_child(head)
	# parked free vehicles bazaar/station ke paas: auto, tractor, bike
	_load_model(self, "auto-rickshaw", Vector3(-4.2, 0, 30), 1.85, 0.0)
	_load_model(self, "indian-farm-tractor", Vector3(4.4, 0, -18), 2.35, PI)
	_load_model(self, "naked-street-motorcycle", Vector3(-4.4, 0, 6), 1.22, 0.25)
	_load_model(self, "auto-rickshaw", Vector3(9, 0, 38), 1.85, -PI * 0.5)


# ---------- Hindi voice (offline TTS files, espeak-ng) ----------
func _build_audio() -> void:
	for name_text in ["npc1", "npc2", "npc3", "npc4", "landlord", "chaiwala", "delivery", "shopbuy", "horn"]:
		var path: String = "res://assets/audio/" + str(name_text) + ".mp3"
		if not FileAccess.file_exists(path):
			continue
		var stream := AudioStreamMP3.new()
		stream.data = FileAccess.get_file_as_bytes(path)
		var ap := AudioStreamPlayer.new()
		ap.stream = stream
		ap.volume_db = -4.0
		add_child(ap)
		audio_players[name_text] = ap

func _play_voice(name_text: String) -> void:
	if audio_players.has(name_text):
		(audio_players[name_text] as AudioStreamPlayer).play()

# ---------- traffic: car/auto/bike sadak par ----------
func _build_traffic() -> void:
	var specs := [
		["realistic-modern-car", 1.42, 2.2, -70.0, 1.0, 9.0],
		["auto-rickshaw", 1.85, -2.2, 40.0, -1.0, 6.0],
		["naked-street-motorcycle", 1.22, 2.6, 10.0, 1.0, 11.0],
		["indian-farm-tractor", 2.35, -2.4, -30.0, -1.0, 4.5],
		["auto-rickshaw", 1.85, 2.2, -45.0, 1.0, 6.5],
	]
	for spec in specs:
		var root := _load_model(self, spec[0], Vector3(spec[2], 0, spec[3]), spec[1],
			0.0 if spec[4] > 0.0 else PI)
		if root:
			traffic.append({"root": root, "dir": spec[4], "speed": spec[5],
				"lane": spec[2], "horn_cd": randf_range(4.0, 14.0)})

func _update_traffic(delta: float) -> void:
	for t in traffic:
		var root: Node3D = t["root"]
		var dir: float = t["dir"]
		var speed: float = t["speed"]
		# player/NPC saamne ho to rukna + horn
		var ahead := root.global_position + Vector3(0, 0, dir * 7.0)
		var blocked := false
		if not driving and absf(player.global_position.x - root.global_position.x) < 2.2 \
				and (player.global_position.z - root.global_position.z) * dir > 0.0 \
				and (player.global_position.z - root.global_position.z) * dir < 8.0:
			blocked = true
		if blocked:
			speed = 0.0
			t["horn_cd"] = float(t["horn_cd"]) - delta
			if float(t["horn_cd"]) <= 0.0:
				_play_voice("horn")
				t["horn_cd"] = 2.5
		root.position.z += dir * speed * delta
		root.position.y = absf(sin(root.position.z * 1.4)) * 0.02
		if root.position.z > 78.0:
			root.position.z = -78.0
		elif root.position.z < -78.0:
			root.position.z = 78.0

# ---------- interiors: chai dukaan + kiraye ka kamra andar ----------
func _build_interiors() -> void:
	# chai dukaan interior (bazaar, x=10.5 z=-40 shop ke peeche alag room)
	_make_room(Vector3(30, 0, -40), "चाय दुकान — अंदर", Color(0.94, 0.82, 0.62))
	_make_room(Vector3(24, 0, 44), "मेरा किराये का कमरा", Color(0.85, 0.88, 0.94))

func _make_room(pos: Vector3, title: String, wall: Color) -> void:
	var r := Node3D.new()
	r.position = pos
	add_child(r)
	_box_tex(r, Vector3(0, 0.06, 0), Vector3(9, 0.12, 9), "concrete", Color(0.92, 0.9, 0.86), true, 0.3)
	_box_tex(r, Vector3(0, 1.7, -4.5), Vector3(9, 3.4, 0.3), "plaster", wall, true, 0.3)
	_box_tex(r, Vector3(-4.5, 1.7, 0), Vector3(0.3, 3.4, 9), "plaster", wall, true, 0.3)
	_box_tex(r, Vector3(4.5, 1.7, 0), Vector3(0.3, 3.4, 9), "plaster", wall, true, 0.3)
	_box_tex(r, Vector3(-2.8, 1.7, 4.5), Vector3(3.4, 3.4, 0.3), "plaster", wall, true, 0.3)
	_box_tex(r, Vector3(2.8, 1.7, 4.5), Vector3(3.4, 3.4, 0.3), "plaster", wall, true, 0.3)
	_box_tex(r, Vector3(0, 3.55, 0), Vector3(9.4, 0.3, 9.4), "tin", Color(0.8, 0.72, 0.64), false, 0.3)
	# furniture: counter/bed, table, kursi, almari
	_box(r, Vector3(-2.6, 0.55, -3.2), Vector3(3.6, 1.1, 1.1), Color(0.5, 0.34, 0.2), true)
	_box(r, Vector3(2.8, 0.4, -3.4), Vector3(2.2, 0.8, 1.1), Color(0.35, 0.5, 0.75), true)
	_box(r, Vector3(0.4, 0.45, 0.6), Vector3(1.6, 0.9, 1.0), Color(0.62, 0.45, 0.3), true)
	_box(r, Vector3(3.9, 1.1, 1.8), Vector3(0.9, 2.2, 1.6), Color(0.45, 0.3, 0.18), true)
	_cyl(r, Vector3(-3.6, 0.35, 2.8), 0.32, 0.7, Color(0.75, 0.3, 0.25), 12)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.0, 0)
	lamp.light_color = Color(1, 0.88, 0.7)
	lamp.light_energy = 1.1
	lamp.omni_range = 10.0
	r.add_child(lamp)
	_sphere(r, Vector3(0, 3.1, 0), 0.16, Color(1, 0.92, 0.7))
	_sign(r, Vector3(0, 2.9, -4.25), title, Color(0.35, 0.2, 0.1), 86)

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
	_update_traffic(delta)
	if delivery_box and not driving:
		delivery_box.global_position = player.global_position + Vector3(0, 2.05, 0)
		delivery_box.rotation.y = player_body.rotation.y
	voice_cooldown = maxf(0.0, voice_cooldown - delta)
	if voice_cooldown <= 0.0 and not driving:
		for n in npcs:
			if player.global_position.distance_to((n["root"] as Node3D).global_position) < 3.0:
				_play_voice("npc" + str(randi_range(1, 4)))
				voice_cooldown = 9.0
				break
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
		if player_body:
			player_body.position.y = absf(sin(walk_phase)) * (0.09 if running else 0.055)
			player_body.rotation.z = sin(walk_phase) * 0.07
			player_body.rotation.x = (0.16 if running else 0.07) + sin(walk_phase * 2.0) * 0.02
	else:
		_animate_humanoid(limbs, walk_phase, 0.0)
		if player_body:
			player_body.position.y = lerpf(player_body.position.y, 0.0, delta * 8.0)
			player_body.rotation.z = lerpf(player_body.rotation.z, 0.0, delta * 8.0)
			player_body.rotation.x = lerpf(player_body.rotation.x, 0.0, delta * 8.0)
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
		root.position.y = absf(sin(float(n["phase"]))) * 0.055
		root.rotation.z = sin(float(n["phase"])) * 0.065
		root.rotation.x = 0.06 + sin(float(n["phase"]) * 2.0) * 0.018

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
	var mtexts := {1: "Mission: किराये का कमरा ढूँढो (पीला निशान)", 2: "Mission: चाय दुकान वाले से मिलो",
		3: "Mission: सामान उठाओ", 4: "Mission: सामान स्टेशन पहुँचाओ",
		5: "Mission: ₹700 जमा करके दुकान खरीदो (पास ₹%d)" % money, 6: "दुकान तुम्हारी! Chapter 2 पूरा"}
	mission_label.text = mtexts.get(mission, "")
	if not driving and mission < 6 and player.global_position.distance_to(marker_pos) < 4.0:
		prompt_label.text = "F दबाओ — बात करो"
	elif driving:
		prompt_label.text = "E दबाओ — गाड़ी से उतरो"
	elif player.global_position.distance_to(car.global_position) < 3.6:
		prompt_label.text = "E दबाओ - गाड़ी में बैठो"
	else:
		prompt_label.text = ""

func _process(_delta: float) -> void:
	frames += 1
	if screenshot_mode and frames == 25:
		# pose for proof shot: player near car on bazaar street, morning light
		time_of_day = 0.37
		player.global_position = Vector3(-0.6, 0.2, 21.0)
		player_body.rotation.y = 0.35
		cam_yaw = 0.35
		cam_pitch = -0.17
	if screenshot_mode and frames == 45:
		var img := get_viewport().get_texture().get_image()
		var path := OS.get_user_data_dir() + "/nirmali-godot-screenshot.png"
		img.save_png(path)
		print("SCREENSHOT_SAVED:", path, " size:", img.get_size())
		get_tree().quit()
	if screenshot_mode and frames > 600:
		print("SCREENSHOT_TIMEOUT")
		get_tree().quit()
