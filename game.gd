extends "res://main.gd"

const Net = preload("res://net.gd")
const BASE = [Vector3(0, 0, 205), Vector3(0, 0, -205)]
const COL = [Color(0.15, 0.45, 1.0), Color(1.0, 0.12, 0.08)]
var team := 0
var net := Net.new()
var my_id := 1000 + randi() % 1000000
var foes := {}
var still: MultiMesh
var hp := 100
const Garage = preload("res://garage.gd")
var garage := Garage.new()
const Social = preload("res://social.gd")
var social := Social.new()
const Showcase = preload("res://showcase.gd")
var showcase := Showcase.new()
var maxhp := 100
var dmg := 25
var turbo := 0.0
var got := 0
var note := ""
var note_t := 0.0
var kills := 0
var deaths := 0
var playing := false
var send_t := 0.0
var ui := Control.new()
const War = preload("res://war.gd")
var war := War.new()
var dust: CPUParticles3D
var hurt_a := 0.0
var loading := false
var last_turret := 0.0
var heal := 0.0
var shell_mat := StandardMaterial3D.new()

func _ready() -> void:
	super()
	add_child(war)
	dust = war.smoke(tank, Vector3(-3.3, 0.3, 0), 30, 1.1, 0.9, Color(0.45, 0.36, 0.24, 0.5))
	still = tracks.duplicate()
	graphics()
	add_child(net)
	net.got.connect(on_msg)
	build_ui()

func graphics() -> void:
	for c in get_children():
		if c is WorldEnvironment:
			var e: Environment = c.environment
			e.glow_enabled = true
			e.fog_light_color = world.MAPS[world.map_id][3]
			e.fog_density = 0.0022
			e.ambient_light_energy = 1.2
			e.glow_intensity = 0.6
			e.adjustment_enabled = true
			e.adjustment_saturation = 1.18
			e.adjustment_contrast = 1.08
			var s: ProceduralSkyMaterial = e.sky.sky_material
			s.sky_top_color = Color(0.2, 0.38, 0.7)
			s.sky_horizon_color = world.MAPS[world.map_id][3]
			s.ground_horizon_color = s.sky_horizon_color
		elif c is DirectionalLight3D:
			c.light_color = Color(1.0, 0.83, 0.62)
			c.rotation_degrees = Vector3(-46, 40, 0)
			c.shadow_blur = 1.5
			c.directional_shadow_max_distance = 80.0

func boom(pos: Vector3, r: float) -> void:
	war.explode(pos, r)
	war.flash(pos, r)
	if r < 1.0:
		if pos.distance_to(tank.position) < 6.5:
			war.sound("fire", 3.0)
		else:
			war.at("fire", pos, 3.0, 0.92)
	elif r >= 4.0:
		war.at("boom", pos, 6.0, 0.8)
		var column := war.smoke(war, pos, 30, 4.0, 2.0, Color(0.05, 0.05, 0.05, 0.8))
		get_tree().create_timer(12.0).timeout.connect(column.queue_free)
		var blaze := war.smoke(war, pos, 16, 0.8, 0.9, Color(1.0, 0.45, 0.1, 0.9))
		blaze.mesh = war.fire_q
		get_tree().create_timer(10.0).timeout.connect(blaze.queue_free)
	else:
		war.at("boom", pos, -2.0, 1.45)
		war.crater(pos, 3.5)
	var m := SphereMesh.new()
	m.radius = 0.25
	m.height = 0.5
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1, 0.7, 0.2), Color(0.25, 0.22, 0.2, 0.8), Color(0.35, 0.35, 0.35, 0)])
	var p := CPUParticles3D.new()
	p.mesh = m
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(10 * r) + 6
	p.lifetime = 1.2
	p.spread = 180.0
	p.initial_velocity_min = r
	p.initial_velocity_max = r * 3.0
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.gravity = Vector3(0, 1.5, 0)
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(draw_ui)
	var menu := VBoxContainer.new()
	var code := LineEdit.new()
	code.text = "1234"
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var online := Button.new()
	online.text = "ONLINE - أونلاين"
	var bots := Button.new()
	bots.text = "BOTS - ضد الكمبيوتر"
	var pick := Button.new()
	pick.text = "الخريطة: %s  ⟳" % world.MAPS[world.map_id][0]
	pick.pressed.connect(next_map)
	for c in [pick, code, online, bots]:
		c.custom_minimum_size = Vector2(460, 90)
		c.add_theme_font_size_override("font_size", 36)
		menu.add_child(c)
	var shop := Button.new()
	shop.text = "المرآب والمتجر"
	shop.icon = load("res://icon_coin.svg")
	shop.add_theme_constant_override("icon_max_width", 56)
	shop.add_theme_font_size_override("font_size", 36)
	shop.custom_minimum_size = Vector2(460, 90)
	menu.add_child(shop)
	showcase.game = self
	add_child(showcase)
	garage.demo.connect(showcase.play)
	social.g = garage
	social.map_id = world.map_id
	add_child(social)
	var friends := Button.new()
	friends.text = "الأصدقاء والفريق"
	friends.custom_minimum_size = Vector2(460, 90)
	friends.add_theme_font_size_override("font_size", 36)
	friends.pressed.connect(social.open)
	menu.add_child(friends)
	social.go.connect(func(room): start(true, room, menu))
	if Engine.has_meta("go"):
		start.call_deferred(true, Engine.get_meta("go"), menu)
		Engine.remove_meta("go")
	layer.add_child(menu)
	layer.add_child(garage)
	garage.hide()
	shop.pressed.connect(open_garage.bind(menu))
	garage.changed.connect(garage_changed.bind(menu))
	apply()
	for pair in [[pick, "map"], [online, "online"], [bots, "bots"]]:
		pair[0].icon = load("res://icon_%s.svg" % pair[1])
		pair[0].add_theme_constant_override("icon_max_width", 56)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	online.pressed.connect(func(): start(true, code.text, menu))
	bots.pressed.connect(func(): start(false, "", menu))

func apply() -> void:
	var s := garage.stats()
	maxhp = s.hp
	hp = maxhp
	dmg = s.dmg
	hud.reload_time = s.reload
	Garage.dress(tank, turret, garage.look())
	shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shell_mat.albedo_color = Garage.SHELLS[garage.data.shell][1]

func scored() -> void:
	got += 1
	var gold := 150
	note = "دبابة مدمرة! +150"
	if got == 3:
		gold += 500
		note = "المهمة تمت! +650"
	elif got > 1 and got % 2 == 0:
		gold += 100
		note = "سلسلة نارية! +250"
	garage.reward(gold, 60)
	note_t = 2.5

func kit_text(b: Button, i: int) -> void:
	b.text = "×%d" % garage.data.kits[i]

func use_kit(b: Button, i: int) -> void:
	if garage.data.kits[i] <= 0 or hp <= 0:
		return
	garage.data.kits[i] -= 1
	garage.save()
	if i == 0:
		hp = mini(maxhp, hp + int(maxhp * 0.6))
	else:
		turbo = 8.0
	war.sound("reload")
	kit_text(b, i)

func open_garage(menu: Control) -> void:
	menu.hide()
	garage.rebuild()
	garage.show()

func garage_changed(menu: Control) -> void:
	apply()
	menu.visible = not garage.visible

func next_map() -> void:
	Engine.set_meta("map", (world.map_id + 1) % 4)
	get_tree().reload_current_scene()

func start(use_net: bool, room: String, menu: Control) -> void:
	showcase.stop()
	if garage.visible:
		garage.close()
	menu.queue_free()
	hp = maxhp
	var view := get_viewport().get_visible_rect().size
	for i in 2:
		var kit := Button.new()
		kit.icon = load("res://icon_%s.svg" % Garage.KITS[i][2])
		kit.add_theme_constant_override("icon_max_width", 48)
		kit.add_theme_font_size_override("font_size", 28)
		kit.size = Vector2(130, 76)
		kit.position = Vector2(view.x / 2 - 140 + i * 150, view.y - 96)
		kit_text(kit, i)
		kit.pressed.connect(use_kit.bind(kit, i))
		ui.get_parent().add_child(kit)
	var back := Button.new()
	back.text = "القائمة"
	back.icon = load("res://icon_menu.svg")
	back.add_theme_constant_override("icon_max_width", 36)
	back.size = Vector2(180, 60)
	back.position = Vector2(get_viewport().get_visible_rect().size.x / 2 - 90, 10)
	back.pressed.connect(get_tree().reload_current_scene)
	ui.get_parent().add_child(back)
	if use_net and social.party() != "":
		my_id = (my_id >> 1) * 2 + int(social.party()) % 2
	social.match_started("r" + room + "-" + str(world.map_id) if use_net else "")
	playing = true
	if use_net:
		team = my_id % 2
		net.join(room + "-" + str(world.map_id))
	else:
		for i in 8:
			var f := add_foe(i + 1, true, 0 if i < 3 else 1)
			f.n.position = spawn(f.team)
	tank.position = spawn(team)
	tank.rotation.y = PI / 2 if team == 0 else -PI / 2
	yaw = 0.0 if team == 0 else PI
	paint(tank, team)

func spawn(tm: int) -> Vector3:
	return BASE[tm] + Vector3(randf_range(-30, 30), 0, randf_range(-8, 8))

func team_of(id: int) -> int:
	if id == my_id:
		return team
	return foes[id].team if foes.has(id) else id % 2

func paint(n: Node3D, tm: int) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(COL[tm], 0.25)
	for mesh in n.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = m
	var torus := TorusMesh.new()
	torus.inner_radius = 3.5
	torus.outer_radius = 3.9
	var rm: StandardMaterial3D = m.duplicate()
	rm.albedo_color = Color(COL[tm], 0.85)
	torus.material = rm
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.scale.y = 0.1
	ring.position.y = 0.12
	n.add_child(ring)

func add_foe(id: int, bot: bool, tm: int) -> Dictionary:
	var n: Node3D = load("res://hull.glb").instantiate()
	var t: Node3D = load("res://turret.glb").instantiate()
	n.add_child(t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = still
	n.add_child(mi)
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 4.2
	l.font_size = 96
	l.pixel_size = 0.009
	l.modulate = COL[tm]
	paint(n, tm)
	n.add_child(l)
	if war.s["engine"]:
		var e := AudioStreamPlayer3D.new()
		e.stream = war.s["engine"]
		e.unit_size = 7.0
		e.max_distance = 70.0
		e.autoplay = true
		n.add_child(e)
	add_child(n)
	if bot:
		Garage.dress(n, t, [randi() % Garage.TANKS.size(), randi() % Garage.COLORS.size(), []])
	foes[id] = {"n": n, "t": t, "l": l, "hp": 100, "bot": bot, "team": tm, "cd": 3.0, "av": 0.0, "pos": Vector3.ZERO, "r": 0.0, "tr": 0.0, "seen": 0.0}
	return foes[id]

func add_shell(from: Vector3, vel: Vector3, who: int, power := 20) -> void:
	shells.append([ball(0.13, from), vel, 1.4, who, power])
	boom(from, 0.7)
	tracer(shells.back()[0], vel)

func tracer(node: Node3D, vel: Vector3) -> void:
	node.basis = Basis(Quaternion(Vector3.RIGHT, vel.normalized())) * Basis.from_scale(Vector3(9, 0.8, 0.8))

func shoot() -> void:
	if not playing or hp <= 0:
		return
	super()
	var sh: Array = shells.back()
	var s := garage.stats()
	var dir: Vector3 = sh[1].normalized()
	sh[1] = dir * 60.0 * s.shot
	sh.append(my_id)
	sh.append(dmg)
	tracer(sh[0], sh[1])
	var p: Vector3 = sh[0].position
	var extra := []
	if s.gun == 3:
		var side := dir.cross(Vector3.UP) * 0.42
		sh[0].position = p + side
		extra = [[p - side, sh[1]]]
	elif s.gun == 4:
		extra = [[p, sh[1].rotated(Vector3.UP, 0.09)], [p, sh[1].rotated(Vector3.UP, -0.09)]]
	for e in extra:
		add_shell(e[0], e[1], my_id, dmg)
	for x in shells.slice(-1 - extra.size()):
		x[0].material_override = shell_mat
		net.send([my_id, "f", x[0].position, x[1], dmg])
	loading = true
	turret.position = -turret.basis.x * 0.35
	create_tween().tween_property(turret, "position", Vector3.ZERO, 0.35)

func blocked(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return world.walls.any(func(r): return r.grow(1.8).has_point(q))

func bot_ai(id: int, f: Dictionary, delta: float) -> void:
	var n: Node3D = f.n
	var t: Node3D = f.t
	var goal: Vector3 = BASE[1 - f.team]
	var best := 100000.0
	if f.team != team and hp > 0:
		goal = tank.position
		best = n.position.distance_to(goal)
	for o in foes.values():
		if o.team != f.team and n.position.distance_to(o.n.position) < best:
			goal = o.n.position
			best = n.position.distance_to(goal)
	var to := goal - n.position
	var want := atan2(-to.z, to.x)
	t.rotation.y = lerp_angle(t.rotation.y, want - n.rotation.y, minf(delta * 2.0, 1.0))
	if to.length() > 22.0:
		f.av = maxf(f.av - delta, 0.0)
		n.rotation.y = lerp_angle(n.rotation.y, want + (1.7 if f.av > 0.0 else 0.0), delta)
		var next := n.position + n.transform.basis.x * 7.0 * delta
		if blocked(next):
			f.av = 2.5
		else:
			n.position = next
			world.crush(Vector2(next.x, next.z))
	f.cd -= delta
	if f.cd <= 0.0 and best < 45.0:
		f.cd = 4.0
		var dir := t.global_transform.basis.x + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05))
		add_shell(t.to_global(Vector3(5.3, 2.2, 0)), dir.normalized() * 60.0, id)

func remote(id: int, f: Dictionary, delta: float) -> void:
	var n: Node3D = f.n
	var t: Node3D = f.t
	var k := minf(delta * 10.0, 1.0)
	n.position = n.position.lerp(f.pos, k)
	n.rotation.y = lerp_angle(n.rotation.y, f.r, k)
	t.rotation.y = lerp_angle(t.rotation.y, f.tr, k)
	n.visible = f.hp > 0
	world.crush(Vector2(n.position.x, n.position.z))
	f.seen += delta
	if f.seen > 5.0:
		n.queue_free()
		foes.erase(id)

func near(a: Vector3, b: Vector3) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < 2.6

func hits() -> void:
	for sh in shells.duplicate():
		var pos: Vector3 = sh[0].position
		var who: int = sh[3]
		var hit := false
		if team_of(who) != team and playing and hp > 0 and near(pos, tank.position):
			hit = true
			hurt(who, sh[4])
		for id in foes:
			var f: Dictionary = foes[id]
			var n: Node3D = f.n
			if f.team != team_of(who) and n.visible and near(pos, n.position):
				hit = true
				if who == my_id:
					war.sound("ping")
				if f.bot:
					f.hp -= sh[4]
					if f.hp <= 0:
						if who == my_id:
							kills += 1
							scored()
							war.sound("kill")
						boom(n.position + Vector3.UP * 2.0, 4.0)
						n.position = spawn(f.team)
						f.hp = 100
		if hit:
			war.at("hit", pos, 4.0)
			boom(pos, 2.0)
			sh[0].queue_free()
			shells.erase(sh)

func hurt(who: int, power: int) -> void:
	hp -= power
	hurt_a = 1.0
	war.shake = 0.8
	war.sound("hit", 2.0, 0.8)
	Input.vibrate_handheld(150)
	if hp <= 0:
		deaths += 1
		boom(tank.position + Vector3.UP * 2.0, 4.0)
		tank.visible = false
		net.send([my_id, "k", who])
		get_tree().create_timer(3.0).timeout.connect(respawn)

func respawn() -> void:
	hp = maxhp
	speed = 0.0
	tank.position = spawn(team)
	tank.visible = true

func on_msg(d: Array) -> void:
	if d.size() < 3 or typeof(d[0]) != TYPE_INT or d[0] == my_id:
		return
	var id: int = d[0]
	var kind := str(d[1])
	if kind == "s" and d.size() >= 7:
		var pos := Vector3(d[2], 0, d[3])
		if not foes.has(id):
			var nf := add_foe(id, false, id % 2)
			nf.n.position = pos
			if d.size() > 7 and d[7] is Array:
				Garage.dress(nf.n, nf.t, d[7])
		var f: Dictionary = foes[id]
		f.pos = pos
		f.r = d[4]
		f.tr = d[5]
		f.hp = d[6]
		f.seen = 0.0
	elif kind == "f" and d.size() >= 4:
		add_shell(d[2], d[3], id, clampi(int(d[4]), 1, 200) if d.size() > 4 else 20)
	elif kind == "k" and int(d[2]) == my_id:
		kills += 1
		scored()

func _process(delta: float) -> void:
	if hp <= 0 or not playing:
		hud.move = Vector2.ZERO
	var standing := world.trees.size()
	turbo = maxf(turbo - delta, 0.0)
	note_t = maxf(note_t - delta, 0.0)
	drive_mult = garage.stats().speed * (1.6 if turbo > 0.0 else 1.0)
	if garage.visible:
		yaw += delta * 0.35
	super(delta)
	if world.trees.size() < standing:
		war.sound("wood")
	var spin := absf(wrapf(turret.rotation.y - last_turret, -PI, PI)) / maxf(delta, 0.001)
	last_turret = turret.rotation.y
	war.drive(speed, hud.move.x, spin, delta)
	dust.emitting = absf(speed) > 1.5
	if playing:
		war.ambience(delta, tank.position)
	if loading and hud.reload <= 0.0:
		loading = false
		war.sound("reload")
	cam.h_offset = randf_range(-0.4, 0.4) * war.shake
	cam.v_offset = randf_range(-0.4, 0.4) * war.shake
	war.shake = move_toward(war.shake, 0.0, delta * 2.0)
	hurt_a = move_toward(hurt_a, 0.0, delta)
	for id in foes.keys():
		var f: Dictionary = foes[id]
		f.l.text = str(f.hp)
		if f.bot:
			bot_ai(id, f, delta)
		else:
			remote(id, f, delta)
	heal += delta * garage.stats().regen
	if heal >= 1.0:
		if playing and hp > 0:
			hp = mini(maxhp, hp + int(heal))
		heal -= int(heal)
	hits()
	send_t -= delta
	if send_t <= 0.0 and playing:
		send_t = 0.1
		net.send([my_id, "s", tank.position.x, tank.position.z, tank.rotation.y, turret.rotation.y, hp, garage.look()])
	ui.queue_redraw()

func draw_ui() -> void:
	if not playing:
		return
	if hurt_a > 0.0:
		ui.draw_rect(Rect2(Vector2.ZERO, ui.size), Color(0.7, 0, 0, hurt_a * 0.35))
	var font := ThemeDB.fallback_font
	ui.draw_texture_rect(load("res://icon_hp.svg"), Rect2(16, 8, 52, 52), false)
	ui.draw_texture_rect(load("res://icon_skull.svg"), Rect2(20, 62, 36, 36), false)
	ui.draw_rect(Rect2(78, 20, 300, 26), Color(0, 0, 0, 0.5))
	ui.draw_rect(Rect2(78, 20, 300.0 * maxi(hp, 0) / maxhp, 26), Color(1.0 - float(hp) / maxhp, float(hp) / maxhp, 0.15))
	if playing:
		ui.draw_string(ThemeDB.fallback_font, Vector2(20, 130), "المهمة: دمّر 3 دبابات (%d/3)" % mini(got, 3), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.85, 0.35))
	if note_t > 0.0:
		ui.draw_string(ThemeDB.fallback_font, Vector2(0, 160), note, HORIZONTAL_ALIGNMENT_CENTER, ui.size.x, 44, Color(1, 0.82, 0.2, minf(note_t, 1.0)))
	ui.draw_string(font, Vector2(66, 90), "KILLS %d   DEATHS %d   %s" % [kills, deaths, net.status], HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
	var c := Vector2(ui.size.x - 130, 130)
	ui.draw_circle(c, 110, Color(0, 0, 0, 0.45))
	ui.draw_circle(c, 7, Color.GREEN)
	for f in foes.values():
		var rel: Vector3 = f.n.position - tank.position
		ui.draw_circle(c + (Vector2(rel.x, rel.z).rotated(yaw) * 0.9).limit_length(102), 7, COL[f.team])
	if hp > 0:
		var aim := cam.unproject_position(turret.to_global(Vector3(30, 2.2, 0)))
		ui.draw_arc(aim, 22, 0, TAU, 32, Color(0.4, 1, 0.4), 2)
		ui.draw_circle(aim, 3, Color(0.4, 1, 0.4))
