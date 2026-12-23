extends Node3D

# الاسم، لون الأرض، نسبة التغطية، لون الأفق، لون الطريق
const MAPS = [["القرية", Color(0.3, 0.45, 0.1), 0.0, Color(0.86, 0.71, 0.54), Color(1, 1, 1)],
	["المدينة", Color(0.34, 0.33, 0.31), 1.0, Color(0.68, 0.7, 0.74), Color(0.32, 0.34, 0.38)],
	["الصحراء", Color(0.78, 0.6, 0.36), 0.92, Color(0.93, 0.76, 0.5), Color(1.2, 1.05, 0.8)],
	["الثلج", Color(0.86, 0.89, 0.95), 0.94, Color(0.76, 0.82, 0.9), Color(0.85, 0.88, 1.0)]]
# العرض، العمق، الطوابق، الخامة، سقف مائل
const B = {"apartment": [10.0, 7.0, 3, "brick", false], "house": [6.0, 5.0, 1, "plaster", true],
	"tower": [12.0, 10.0, 5, "plaster", false], "shop": [9.0, 7.0, 2, "brick", true]}
const TINT = [Color(1, 1, 1), Color(0.72, 0.84, 1.0), Color(1.0, 0.8, 0.56), Color(1.0, 0.72, 0.7)]
var map_id := int(Engine.get_meta("map", 0))
var kinds := ["pine", "oak"]
var cache := {}
var mats := {}
var parts := {}
var walls := []
var boxes := []
var off := Vector2.ZERO
var trees := []
var rng := RandomNumberGenerator.new()

static func mesh_of(file: String) -> Mesh:
	var n: Node = load(file).instantiate()
	var mi := n as MeshInstance3D
	if mi == null:
		mi = n.find_children("*", "MeshInstance3D", true, false)[0]
	var m := mi.mesh
	n.free()
	return m

func _ready() -> void:
	rng.seed = 7
	ground()
	match map_id:
		0:
			grass()
			town()
			woods()
		1:
			city()
		2:
			desert()
		3:
			kinds = ["pine"]
			for o in [Vector2.ZERO, Vector2(-100, 100), Vector2(100, -100)]:
				off = o
				village()
			woods()

func woods() -> void:
	for f in [[45, -48, 22], [-48, -46, 24], [-52, 48, 24], [50, 50, 24], [-85, 22, 14], [82, -25, 16], [25, 80, 18], [-25, -85, 18], [200, 40, 28], [-200, -40, 28], [200, -150, 30], [-200, 150, 30], [50, 170, 18], [-55, -170, 18], [190, 170, 28], [-190, -170, 28]]:
		forest(f[0], f[1], f[2])

func city() -> void:
	for x in [-150, -50, 50, 150]:
		for z in [-150, -50, 50, 150]:
			put("tower", x - 14, z - 14, 0.0, Vector2.ZERO)
			put("apartment", x + 16, z - 10, PI / 2, Vector2.ZERO)
			put("shop", x - 2, z + 17, PI, Vector2.ZERO)
			put("sandbags", x + 14, z + 7, 0.0, Vector2(4.6, 0.8))

func desert() -> void:
	var sizes := {"ruin": Vector2(8, 6), "wall": Vector2(6.5, 0.8), "sandbags": Vector2(4.6, 0.8), "house": Vector2(6, 5)}
	for i in 130:
		var x := rng.randf_range(-200, 200)
		var z := rng.randf_range(-175, 175)
		if absf(fposmod(x + 50, 100) - 50) < 10.0 or absf(fposmod(z + 50, 100) - 50) < 10.0:
			continue
		var k: String = sizes.keys()[i % 4]
		put(k, x, z, rng.randi_range(0, 3) * PI / 2, sizes[k])

func noise_tex(normal: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	var t := NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.as_normal_map = normal
	t.bump_strength = 6.0
	return t

func shader_mat(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m

func img_tex(f: String) -> ImageTexture:
	var i: Image = load("res://%s.jpg" % f).get_image()
	if i.is_compressed():
		i.decompress()
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)

func ground() -> void:
	var m := shader_mat("""
shader_type spatial;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform vec3 cover : source_color;
uniform float amt;
uniform vec3 road_col;
uniform sampler2D grass_t : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_t : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D bump : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec2 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float big = texture(tex, p * 0.007).r;
	vec3 grass = texture(grass_t, p * 0.18).rgb * (0.65 + 0.7 * texture(tex, p * 0.023).r);
	vec3 dirt = texture(dirt_t, p * 0.15).rgb;
	grass = mix(grass, cover * (0.7 + dot(dirt, vec3(0.7))), amt);
	float axis = min(abs(mod(p.x + 50.0, 100.0) - 50.0), abs(mod(p.y + 50.0, 100.0) - 50.0));
	float road = 1.0 - smoothstep(3.0, 5.0, axis + (big - 0.5) * 3.0);
	float rut = road * (1.0 - smoothstep(0.2, 0.55, abs(axis - 1.45)));
	ALBEDO = mix(grass, dirt * road_col, max(smoothstep(0.58, 0.72, big) * (1.0 - amt), road)) * (1.0 - 0.35 * rut);
	NORMAL_MAP = texture(bump, p * 0.15).rgb;
	ROUGHNESS = 0.95;
}
""")
	m.set_shader_parameter("cover", MAPS[map_id][1])
	m.set_shader_parameter("amt", MAPS[map_id][2])
	var rc: Color = MAPS[map_id][4]
	m.set_shader_parameter("road_col", Vector3(rc.r, rc.g, rc.b))
	m.set_shader_parameter("tex", noise_tex(false))
	m.set_shader_parameter("bump", img_tex("ground_n"))
	m.set_shader_parameter("grass_t", img_tex("ground_grass"))
	m.set_shader_parameter("dirt_t", img_tex("ground_dirt"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(500, 500)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = m
	add_child(mi)

# أعشاب تتحرك مع الرياح
func grass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := i * 0.9
		var base := Vector3(cos(a), 0, sin(a)) * 0.1 * (i % 3)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.05
		var tip := base + Vector3(cos(a) * 0.14, 0.3 + 0.045 * i, sin(a) * 0.14)
		for v in [base - side, base + side, tip]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mesh := st.commit()
	var m := shader_mat("""
shader_type spatial;
render_mode cull_disabled;
varying float h;
void vertex() {
	h = VERTEX.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 2.0 + w.x * 0.5 + w.z * 0.3) * h * h * 0.35;
}
void fragment() {
	ALBEDO = mix(vec3(0.04, 0.09, 0.01), vec3(0.28, 0.4, 0.07), h * 1.7);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ROUGHNESS = 1.0;
}
""")
	for cx in range(-240, 240, 40):
		for cz in range(-240, 240, 40):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = 230
			for i in 230:
				var p := Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
				var s := rng.randf_range(0.7, 1.4)
				if absf(p.x + cx + 20) < 5.0 or absf(p.z + cz + 20) < 5.0:
					s = 0.0
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), p))
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = m
			node.position = Vector3(cx + 20, 0, cz + 20)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = 75.0
			add_child(node)

func put(file: String, x: float, z: float, yaw: float, size: Vector2) -> void:
	x += off.x
	z += off.y
	var n: Node3D
	if B.has(file):
		var house := MeshInstance3D.new()
		house.mesh = building(file, rng.randi() % 4)
		size = Vector2(B[file][0], B[file][1])
		n = house
	else:
		n = load("res://%s.glb" % file).instantiate()
	n.position = Vector3(x, 0, z)
	n.rotation.y = yaw
	add_child(n)
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for g: MeshInstance3D in meshes:
		boxes.append((g.global_transform * g.get_aabb()).grow(0.7))
	if absf(sin(yaw)) > 0.5:
		size = Vector2(size.y, size.x)
	walls.append(Rect2(Vector2(x, z) - size / 2.0, size))

func town() -> void:
	for o in [Vector2.ZERO, Vector2(100, 100), Vector2(-100, 100), Vector2(100, -100), Vector2(-100, -100)]:
		off = o
		village()

func village() -> void:
	for p in [[18, -12, 0.0], [32, -12, 0.0], [18, 12, PI], [-20, 12, PI], [-34, 12, PI]]:
		put("apartment", p[0], p[1], p[2], Vector2(10, 7))
	for p in [[-17, -11, 0.0], [-29, -11, 0.0], [32, 11, PI], [-11, -24, PI / 2], [-11, -35, PI / 2]]:
		put("house", p[0], p[1], p[2], Vector2(6, 5))
	put("church", 19, -32, -PI / 2, Vector2(9, 16))
	for p in [[-44, -11, 0.0], [12, 27, -PI / 2], [46, 11, PI]]:
		put("ruin", p[0], p[1], p[2], Vector2(8, 6))
	for p in [[7, -6.5, 0.0], [-8, 6.5, 0.0], [-6.5, -9, PI / 2], [40, -6.5, 0.0]]:
		put("sandbags", p[0], p[1], p[2], Vector2(4.6, 0.8))
	for i in 4:
		put("wall", -8, 22 + i * 6.5, PI / 2, Vector2(6.5, 0.8))
		put("wall", 30 + i * 6.5, -24, 0.0, Vector2(6.5, 0.8))

func forest(cx: float, cz: float, rad: float) -> void:
	for kind in [["pine", 30], ["oak", 12]]:
		if not kind[0] in kinds:
			continue
		var count: int = kind[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_of("res://%s.glb" % kind[0])
		mm.instance_count = count
		for i in count:
			var p := Vector2(cx, cz) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * rad
			var s := rng.randf_range(0.8, 1.35)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0, p.y))
			mm.set_instance_transform(i, xf)
			trees.append([p, mm, i, xf])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)

# الدبابة تُسقط الأشجار التي تصطدم بها
func crush(pos: Vector2) -> void:
	for k in range(trees.size() - 1, -1, -1):
		var t: Array = trees[k]
		var at: Vector2 = t[0]
		if pos.distance_to(at) < 2.6:
			trees.remove_at(k)
			var dir := (at - pos).normalized()
			var axis := Vector3(dir.y, 0, -dir.x).normalized()
			create_tween().tween_method(fall.bind(t[1], t[2], t[3], axis), 0.0, 1.45, 0.8)

func fall(a: float, mm: MultiMesh, i: int, xf: Transform3D, axis: Vector3) -> void:
	mm.set_instance_transform(i, Transform3D(Basis(axis, a) * xf.basis, xf.origin))

func mat(id: String) -> Material:
	if mats.is_empty():
		var src := mesh_of("res://house.glb")
		for i in src.get_surface_count():
			var m: BaseMaterial3D = src.surface_get_material(i).duplicate()
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.3
			mats[m.resource_name] = m
		var lamp := StandardMaterial3D.new()
		lamp.albedo_color = Color(1.0, 0.75, 0.4)
		lamp.emission_enabled = true
		lamp.emission = Color(1.0, 0.65, 0.3)
		lamp.emission_energy_multiplier = 1.5
		mats["lit"] = lamp
	return mats.get(id)

func cube(m: String, size: Vector3, pos: Vector3, turn := Basis.IDENTITY, mesh: Mesh = null) -> void:
	if mesh == null:
		var box := BoxMesh.new()
		box.size = size
		mesh = box
	if not parts.has(m):
		parts[m] = SurfaceTool.new()
	parts[m].append_from(mesh, 0, Transform3D(turn, pos))

# مبنى مفصل: نوافذ وأبواب وشرفات وأفاريز وأسقف
func building(key: String, v: int) -> Mesh:
	var id := "%s%d" % [key, v]
	if cache.has(id):
		return cache[id]
	var p: Array = B[key]
	var w: float = p[0]
	var d: float = p[1]
	var floors: int = p[2]
	var h: float = floors * 3.0 + 0.6
	parts = {}
	var wall := "%s%d" % [p[3], v]
	if not mats.has(wall):
		var wm: BaseMaterial3D = mat(p[3]).duplicate()
		wm.albedo_color = TINT[v]
		mats[wall] = wm
	# أنابيب وأنقاض حول المبنى
	for x in [-w / 2 + 0.45, w / 2 - 0.45]:
		cube("steel", Vector3(0.14, h, 0.14), Vector3(x, h / 2, d / 2 + 0.1))
	for i in 16:
		var side := -1.0 if i % 2 == 0 else 1.0
		var size := Vector3.ONE * (0.18 + 0.05 * (i % 4))
		cube("stone", size, Vector3(side * (w / 2 + 0.4), size.y / 3, (i / 16.0 - 0.5) * d), Basis(Vector3(1, 1, 0).normalized(), i * 1.7))
	cube(wall, Vector3(w, h, d), Vector3(0, h / 2, 0))
	cube("stone", Vector3(w + 0.3, 0.9, d + 0.3), Vector3(0, 0.45, 0))
	for x in [-w / 2, w / 2]:
		for z in [-d / 2, d / 2]:
			cube("stone", Vector3(0.45, h, 0.45), Vector3(x, h / 2, z))
	for f in floors:
		var y := f * 3.0 + 2.0
		cube("stone", Vector3(w + 0.35, 0.2, d + 0.35), Vector3(0, y + 1.5, 0))
		for side in 4:
			var turn := Basis(Vector3.UP, side * PI / 2)
			var span := w if side % 2 == 0 else d
			var face := (d if side % 2 == 0 else w) / 2
			var count := int(span / 2.4)
			for i in count:
				var x := (i + 0.5) * span / count - span / 2
				if f == 0 and side == 0 and i == count / 2:
					cube("wood", Vector3(1.3, 2.4, 0.2), turn * Vector3(x, 1.3, face), turn)
					cube("stone", Vector3(1.8, 0.25, 0.45), turn * Vector3(x, 2.65, face), turn)
					cube("stone", Vector3(1.8, 0.2, 0.9), turn * Vector3(x, 0.1, face + 0.4), turn)
					continue
				var at := turn * Vector3(x, y, face)
				cube("wood", Vector3(1.3, 1.65, 0.14), at, turn)
				cube("lit" if (i + f * 3 + side + v) % 7 == 0 else "glass", Vector3(1.05, 1.4, 0.2), at, turn)
				cube("wood", Vector3(1.05, 0.08, 0.24), at, turn)
				if floors < 4:
					for sx in [-0.84, 0.84]:
						cube("wood", Vector3(0.34, 1.65, 0.1), turn * Vector3(x + sx, y, face + 0.05), turn)
				cube("wood", Vector3(0.08, 1.4, 0.24), at, turn)
				cube("stone", Vector3(1.55, 0.14, 0.4), at - Vector3(0, 0.9, 0), turn)
				cube("stone", Vector3(1.45, 0.2, 0.28), at + Vector3(0, 0.93, 0), turn)
				if f > 0 and side == 0 and i % 2 == 1:
					cube("stone", Vector3(2.0, 0.16, 1.0), turn * Vector3(x, y - 1.05, face + 0.5), turn)
					cube("steel", Vector3(2.0, 0.08, 0.08), turn * Vector3(x, y - 0.15, face + 0.95), turn)
					for k in [-0.96, -0.48, 0.0, 0.48, 0.96]:
						cube("steel", Vector3(0.06, 0.85, 0.06), turn * Vector3(x + k, y - 0.55, face + 0.95), turn)
	if key == "shop":
		cube("tile", Vector3(w - 0.6, 0.12, 1.5), Vector3(0, 3.0, d / 2 + 0.65), Basis(Vector3.RIGHT, 0.3))
		for x in [-w / 2 + 0.4, w / 2 - 0.4]:
			cube("steel", Vector3(0.1, 2.8, 0.1), Vector3(x, 1.4, d / 2 + 1.3))
	if p[4]:
		var roof := PrismMesh.new()
		roof.size = Vector3(d + 0.9, 2.6, w + 0.9)
		cube("tile", Vector3.ZERO, Vector3(0, h + 1.3, 0), Basis(Vector3.UP, PI / 2), roof)
		cube("brick", Vector3(0.7, 2.2, 0.7), Vector3(w / 4, h + 1.7, 0))
	else:
		for side in 4:
			var turn := Basis(Vector3.UP, side * PI / 2)
			var span := w if side % 2 == 0 else d
			var face := (d if side % 2 == 0 else w) / 2
			cube(wall, Vector3(span, 0.7, 0.25), turn * Vector3(0, h + 0.35, face - 0.12), turn)
			cube("stone", Vector3(span + 0.35, 0.16, 0.5), turn * Vector3(0, h + 0.75, face - 0.1), turn)
		cube("steel", Vector3(1.6, 1.0, 1.2), Vector3(w / 5, h + 0.5, -d / 6))
		var tank := CylinderMesh.new()
		tank.top_radius = 1.1
		tank.bottom_radius = 1.1
		tank.height = 1.8
		cube("wood", Vector3.ZERO, Vector3(-w / 4, h + 1.5, 0), Basis.IDENTITY, tank)
		for x in [-0.7, 0.7]:
			for z in [-0.7, 0.7]:
				cube("steel", Vector3(0.12, 0.6, 0.12), Vector3(-w / 4 + x, h + 0.3, z))
		cube("steel", Vector3(0.07, 3.2, 0.07), Vector3(w / 3, h + 1.6, d / 4))
		cube("steel", Vector3(1.0, 0.06, 0.06), Vector3(w / 3, h + 2.9, d / 4))
	var out := ArrayMesh.new()
	for m in parts:
		parts[m].set_material(mat(m))
		parts[m].commit(out)
	cache[id] = out
	return out
