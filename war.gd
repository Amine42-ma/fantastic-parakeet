extends Node3D
# أصوات الحرب والمؤثرات

const URL = "https://d8j0ntlcm91z4.cloudfront.net/user_3NoXBPO7r2uUika3fvXYEw0IPED/hf_20261223_"
const IDS = {"tracks": "011358_395ff1e6-04a4-4d5d-81f5-7f88403b669d", "engine": "011420_72e05315-a34d-4577-b800-6a513c944b8f"}
var s := {}
var engine: AudioStreamPlayer
var tracks: AudioStreamPlayer
var turret: AudioStreamPlayer
var shake := 0.0
var amb := 3.0
const OGA = "https://opengameart.org/sites/default/files/"
# أصوات حقيقية بترخيص CC0
const WEB = {"cannon_fire.ogg": {"fire": ""}, "cannon_hit_cannon.ogg": {"hit": ""},
	"25-CC0-bang-sfx.zip": {"boom": "bang_09.ogg", "boom2": "cannon_02.ogg", "boom3": "bang_06.ogg", "mg": "shot_01.ogg"},
	"100-CC0-wood-metal-SFX.zip": {"reload": "metal_close_01.ogg", "wood": "wood_breaking_01.ogg"}}
var booms := AudioStreamRandomizer.new()
var soft: Texture2D
var smoke_q: Mesh
var fire_q: Mesh

func _ready() -> void:
	for k in IDS:
		s[k] = null
	for k in ["thump", "turret", "whistle", "ping", "kill", "wind"]:
		s[k] = load("res://sfx_%s.wav" % k)
	var rev := AudioEffectReverb.new()
	while AudioServer.get_bus_effect_count(0) > 0:
		AudioServer.remove_bus_effect(0, 0)
	rev.room_size = 0.7
	rev.wet = 0.1
	AudioServer.add_bus_effect(0, rev)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	engine = loop(-8.0)
	tracks = loop(-60.0)
	turret = loop(-60.0)
	var wind := loop(-16.0)
	for pair in [[turret, "turret"], [wind, "wind"]]:
		pair[0].stream = s[pair[1]]
		pair[0].finished.connect(pair[0].play)
		pair[0].play()
	soft = load("res://puff.png")
	smoke_q = quad(1.6, false)
	fire_q = quad(1.4, true)
	for k in ["fire", "boom", "hit", "reload", "mg", "wood"]:
		s[k] = null
	for file in WEB:
		web(file)
	for k in IDS:
		fetch(k)
	for i in 35:
		crater(Vector3(randf_range(-95, 95), 0, randf_range(-95, 95)), randf_range(2.0, 5.0), 0.0)
	for p in [Vector3(-44, 3, -11), Vector3(46, 3, 11), Vector3(12, 3, 27)]:
		smoke(self, p, 24, 7.0, 2.5, Color(0.08, 0.07, 0.07, 0.55))

func loop(db: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.volume_db = db
	add_child(a)
	return a

# من ملفات اللعبة، وإلا يُنزَّل مرة واحدة ويُحفظ في الهاتف
func fetch(k: String) -> void:
	var a: AudioStreamMP3
	var res: String = "res://%s.mp3" % k
	if ResourceLoader.exists(res):
		a = load(res)
	else:
		var path: String = "user://%s.mp3" % k
		if not FileAccess.file_exists(path):
			var h := HTTPRequest.new()
			add_child(h)
			h.download_file = path
			h.request(URL + IDS[k] + ".mp3")
			var r: Array = await h.request_completed
			h.queue_free()
			if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
				DirAccess.remove_absolute(path)
				return
		a = AudioStreamMP3.new()
		a.data = FileAccess.get_file_as_bytes(path)
	a.loop = k == "engine" or k == "tracks"
	s[k] = a
	var players: Array = [engine] if k == "engine" else ([tracks] if k == "tracks" else [])
	for p in players:
		p.stream = a
		p.play()

func sound(k: String, db := 0.0, pitch := 1.0) -> void:
	if k == "fire" or k == "boom":
		sound("thump", db, pitch)
	if not s[k]:
		return
	var a := AudioStreamPlayer.new()
	a.stream = s[k]
	a.volume_db = db
	a.pitch_scale = pitch * randf_range(0.94, 1.06)
	add_child(a)
	a.finished.connect(a.queue_free)
	a.play()

# صوت في مكانه، مع تأخير حسب سرعة الصوت
func at(k: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if k == "fire" or k == "boom":
		at("thump", pos, db, pitch)
	if not s[k]:
		return
	var d := get_viewport().get_camera_3d().global_position.distance_to(pos)
	if d > 35.0:
		await get_tree().create_timer(d / 343.0).timeout
	var a := AudioStreamPlayer3D.new()
	a.stream = s[k]
	a.position = pos
	a.volume_db = db
	a.max_db = 6.0
	a.unit_size = 25.0
	a.attenuation_filter_cutoff_hz = 3500.0
	a.pitch_scale = pitch * randf_range(0.92, 1.08)
	add_child(a)
	a.finished.connect(a.queue_free)
	a.play()

func drive(speed: float, steer: float, spin: float, dt: float) -> void:
	var v := clampf((absf(speed) + absf(steer) * 3.0) / 9.0, 0.0, 1.0)
	var k := minf(dt * 4.0, 1.0)
	engine.pitch_scale = lerpf(engine.pitch_scale, 0.85 + v * 0.55, k)
	engine.volume_db = lerpf(engine.volume_db, -10.0 + v * 8.0, k)
	tracks.pitch_scale = 0.7 + v * 0.5
	tracks.volume_db = lerpf(tracks.volume_db, linear_to_db(v * 0.6 + 0.001), k)
	turret.pitch_scale = 1.0
	turret.volume_db = lerpf(turret.volume_db, linear_to_db(clampf(spin, 0.0, 1.0) * 0.25 + 0.001), k)

# مدفعية ورشاشات بعيدة
func ambience(dt: float, center: Vector3) -> void:
	amb -= dt
	if amb > 0.0:
		return
	amb = randf_range(2.5, 7.0)
	var pos := center + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(50.0, 90.0)
	if randf() < 0.6:
		at("boom", pos, -3.0, randf_range(0.5, 0.75))
	else:
		for i in 8:
			get_tree().create_timer(i * 0.1).timeout.connect(at.bind("mg", pos, -1.0))

func flash(pos: Vector3, power: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1, 0.6, 0.25)
	l.light_energy = power * 3.0
	l.omni_range = 8.0 + power * 4.0
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.25)
	tw.tween_callback(l.queue_free)
	var d := get_viewport().get_camera_3d().global_position.distance_to(pos)
	shake = minf(shake + power * 3.0 / maxf(d, 6.0), 0.8)

# أثر الانفجار على الأرض
func crater(pos: Vector3, size: float, life := 25.0) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.03, 0.02, 0.01, 0.85), Color(0.1, 0.07, 0.04, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var q := PlaneMesh.new()
	q.size = Vector2(size, size)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(pos.x, randf_range(0.03, 0.05), pos.z)
	add_child(mi)
	if life > 0.0:
		get_tree().create_timer(life).timeout.connect(mi.queue_free)

func smoke(parent: Node3D, pos: Vector3, amount: int, life: float, size: float, col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = smoke_q
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0.4, 0.5, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.6
	var g := Gradient.new()
	g.colors = PackedColorArray([col, Color(col.r, col.g, col.b, 0)])
	p.color_ramp = g
	parent.add_child(p)
	return p

func web(file: String) -> void:
	var want: Dictionary = WEB[file]
	var path := "user://" + file
	var bundled := true
	for k in want:
		bundled = bundled and ResourceLoader.exists("res://%s.ogg" % k)
	if not bundled and not FileAccess.file_exists(path):
		var h := HTTPRequest.new()
		add_child(h)
		h.download_file = path
		h.request(OGA + file)
		var r: Array = await h.request_completed
		h.queue_free()
		if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
			DirAccess.remove_absolute(path)
			return
	for k in want:
		var res: String = "res://%s.ogg" % k
		var a: AudioStreamOggVorbis
		if ResourceLoader.exists(res):
			a = load(res)
		else:
			var data := FileAccess.get_file_as_bytes(path)
			if want[k] != "":
				var z := ZIPReader.new()
				if z.open(path) != OK:
					return
				for n in z.get_files():
					if n.ends_with(want[k]):
						data = z.read_file(n)
				z.close()
			a = AudioStreamOggVorbis.load_from_buffer(data)
		if k.begins_with("boom"):
			booms.add_stream(-1, a)
			s["boom"] = booms
		else:
			s[k] = a

func quad(size: float, add: bool) -> QuadMesh:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = soft
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = m
	return q

func solid(size: Vector3, lit: bool) -> BoxMesh:
	var m := StandardMaterial3D.new()
	if not lit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	var box := BoxMesh.new()
	box.size = size
	box.material = m
	return box

func burst(pos: Vector3, mesh: Mesh, count: int, life: float, power: float, grav: float, size: float, cols: Array) -> void:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = count
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = power * 0.3
	p.initial_velocity_max = power
	p.gravity = Vector3(0, grav, 0)
	p.damping_min = 1.0
	p.damping_max = 4.0
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size * 1.4
	p.particle_flag_align_y = grav < -10.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray(cols)
	p.color_ramp = g
	add_child(p)
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

# انفجار: كرة نار وشرر وشظايا ودخان وموجة صدمة
func explode(pos: Vector3, r: float) -> void:
	var k := minf(r, 4.0)
	burst(pos, fire_q, int(8 + 8 * k), 0.3 + 0.12 * k, 4.0 * k, 1.0, k, [Color(1, 0.95, 0.7), Color(1, 0.45, 0.08, 0.9), Color(0.4, 0.05, 0, 0)])
	if r < 1.0:
		return
	burst(pos, solid(Vector3(0.05, 0.45, 0.05), false), int(16 * k), 0.8, 11.0 * sqrt(k), -16.0, 1.0, [Color(1, 0.95, 0.6), Color(1, 0.5, 0.1), Color(1, 0.2, 0, 0)])
	burst(pos, solid(Vector3(0.25, 0.2, 0.3), true), int(6 * k), 1.4, 7.0 * sqrt(k), -18.0, 1.0, [Color(0.2, 0.16, 0.12), Color(0.15, 0.12, 0.1), Color(0.1, 0.08, 0.06)])
	burst(pos, smoke_q, int(7 * k), 2.0 + 0.4 * k, 1.6 * k, 1.4, k * 1.3, [Color(0.1, 0.08, 0.07, 0.8), Color(0.3, 0.26, 0.22, 0.55), Color(0.45, 0.42, 0.4, 0)])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.85, 0.6, 0.6)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.material = m
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.position = Vector3(pos.x, 0.25, pos.z)
	ring.scale = Vector3(0.5, 0.1, 0.5)
	add_child(ring)
	var tw := create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(k * 3.0, 0.1, k * 3.0), 0.35)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(ring.queue_free)
