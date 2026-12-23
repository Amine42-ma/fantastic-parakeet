extends CanvasLayer
# عرض سينمائي لقدرات كل دبابة، مباشرة من المحرك
const Garage = preload("res://garage.gd")
const HOME = Vector3(0, 0, 205)
const LENGTHS = [3.5, 5.6, 3.0, 4.5]
const TAGS = ["المقاتل المتوازن", "سريع وخفيف", "درع صلب", "قناص من بعيد", "أسرع دبابة", "هجوم متواصل", "ضربتان معاً", "حصن متحرك", "مطر من القذائف", "الأسطورة"]
const GUNS = ["مدفع قياسي", "فوهة ثقيلة", "مدفع قنص طويل", "مدفع مزدوج", "ثلاثة صواريخ منتشرة"]
var game
var running := false
var scene := 0
var t := 0.0
var volley := -1
var targets := []
var home_pos := Vector3.ZERO
var home_rot := 0.0
var home_yaw := 0.0
var root := Control.new()

func _ready() -> void:
	layer = 6
	visible = false
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(paint)
	var view := get_viewport().get_visible_rect().size
	var items := [["◀ السابقة", change.bind(-1)], ["✕ خروج", stop], ["التالية ▶", change.bind(1)]]
	for i in 3:
		var b := Button.new()
		b.text = items[i][0]
		b.add_theme_font_size_override("font_size", 28)
		b.size = Vector2(200, 64)
		b.position = Vector2(view.x / 2 - 320 + i * 220, view.y - 82)
		b.pressed.connect(items[i][1])
		root.add_child(b)

func play() -> void:
	running = true
	visible = true
	home_pos = game.tank.position
	home_rot = game.tank.rotation.y
	home_yaw = game.yaw
	game.garage.hide()
	game.hud.hide()
	game.social.mic.hide()
	restart()

func stop() -> void:
	if not running:
		return
	running = false
	visible = false
	clear()
	game.speed = 0.0
	game.tank.position = home_pos
	game.tank.rotation.y = home_rot
	game.yaw = home_yaw
	game.apply()
	game.garage.rebuild()
	game.garage.show()
	game.hud.show()
	game.social.mic.show()

func change(step: int) -> void:
	game.garage.view = wrapi(game.garage.view + step, 0, Garage.TANKS.size())
	restart()

func clear() -> void:
	for x in targets:
		x.n.queue_free()
	targets.clear()

func restart() -> void:
	clear()
	Garage.dress(game.tank, game.turret, game.garage.look())
	game.tank.position = HOME
	game.tank.rotation.y = PI / 2
	game.turret.rotation.y = 0.0
	game.speed = 0.0
	scene = 0
	t = 0.0
	volley = -1
	for off in [0.0, 0.28, -0.28]:
		targets.append(make_target(HOME + Vector3(0, 0, -25).rotated(Vector3.UP, off)))

func label(to: Node, text: String, pos: Vector3, col := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 110
	l.pixel_size = 0.01
	l.modulate = col
	l.position = pos
	to.add_child(l)
	return l

func make_target(pos: Vector3) -> Dictionary:
	var n: Node3D = load("res://hull.glb").instantiate()
	var gun: Node3D = load("res://turret.glb").instantiate()
	n.add_child(gun)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = game.still
	n.add_child(mi)
	game.add_child(n)
	Garage.dress(n, gun, [0, 4, []])
	n.position = pos
	n.rotation.y = -PI / 2
	return {"n": n, "l": label(n, "100", Vector3(0, 5, 0)), "hp": 100, "wait": 0.0}

func fire(s: Dictionary) -> void:
	var p: Vector3 = game.turret.to_global(Vector3(5.3, 2.2, 0))
	var dir: Vector3 = game.turret.global_transform.basis.x.normalized()
	var shots := [[p, dir]]
	if s.gun == 3:
		var side := dir.cross(Vector3.UP) * 0.42
		shots = [[p + side, dir], [p - side, dir]]
	elif s.gun == 4:
		shots = [[p, dir], [p, dir.rotated(Vector3.UP, 0.09)], [p, dir.rotated(Vector3.UP, -0.09)]]
	for e in shots:
		game.add_shell(e[0], e[1] * 60.0 * s.shot, game.my_id, s.dmg)
		game.shells.back()[0].material_override = game.shell_mat
	game.turret.position = -game.turret.basis.x * 0.35
	create_tween().tween_property(game.turret, "position", Vector3.ZERO, 0.35)

func _process(delta: float) -> void:
	if not running:
		return
	t += delta
	if t > LENGTHS[scene]:
		t = 0.0
		scene = (scene + 1) % 4
		volley = -1
		game.tank.position = HOME
		game.speed = 0.0
	var s: Dictionary = game.garage.stats(game.garage.view)
	var off := 0.0
	if scene == 1:
		var v := int(t / 1.4)
		off = [0.0, 0.28, -0.28, 0.0][mini(v, 3)]
		if v > volley and fmod(t, 1.4) > 1.0:
			volley = v
			fire(s)
	elif scene == 2:
		game.speed = 13.0 * s.speed
	game.yaw = game.tank.rotation.y - PI / 2 + off
	for x in targets:
		if x.wait > 0.0:
			x.wait -= delta
			if x.wait <= 0.0:
				x.hp = 100
		x.n.visible = scene != 2 and x.wait <= 0.0
		x.l.text = str(x.hp)
	for sh in game.shells.duplicate():
		var p: Vector3 = sh[0].position
		for x in targets:
			if x.n.visible and Vector2(p.x - x.n.position.x, p.z - x.n.position.z).length() < 2.8:
				x.hp = maxi(x.hp - sh[4], 0)
				var pop := label(game, "-%d" % sh[4], p + Vector3.UP * 3.0, Color(1, 0.8, 0.2))
				var tw := pop.create_tween()
				tw.tween_property(pop, "position:y", pop.position.y + 3.0, 0.8)
				tw.tween_callback(pop.queue_free)
				game.boom(p, 2.0)
				sh[0].queue_free()
				game.shells.erase(sh)
				if x.hp == 0:
					game.boom(x.n.position + Vector3.UP * 2.0, 4.0)
					x.wait = 1.5
				break
	var center: Vector3 = game.tank.position + Vector3(0, 2.2, 0)
	var fwd: Vector3 = game.tank.transform.basis.x.normalized()
	var side := fwd.cross(Vector3.UP)
	var aim := center
	var from := center
	match scene:
		0:
			from = center + fwd.rotated(Vector3.UP, 0.5 + t * 0.35) * 9.5 + Vector3.UP * 0.3
		1:
			from = center - fwd * 12.0 + side * (7.0 - t * 0.6) + Vector3.UP * 3.5
			aim = center + fwd * 10.0
		2:
			from = center + side * 12.0 + fwd * (7.0 - t * 4.0) + Vector3.UP * 0.5
		3:
			from = center + fwd.rotated(Vector3.UP, 1.0 + t * 0.4) * 13.0 + Vector3.UP * 4.0
	game.cam.position = from
	game.cam.look_at(aim)
	root.queue_redraw()

func text(value: String, x: float, y: float, fs: int, col: Color) -> void:
	var font := ThemeDB.fallback_font
	root.draw_string_outline(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_CENTER, root.size.x, fs, 10, Color.BLACK)
	root.draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_CENTER, root.size.x, fs, col)

func paint() -> void:
	var w := root.size.x
	var h := root.size.y
	var k: int = game.garage.view
	var a: Array = Garage.TANKS[k]
	var s: Dictionary = game.garage.stats(k)
	var shots: int = 2 if s.gun == 3 else (3 if s.gun == 4 else 1)
	var gold := Color(1.0, 0.82, 0.25)
	root.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, maxf(1.0 - t / 0.35, 0.0)))
	root.draw_rect(Rect2(0, 0, w, 60), Color.BLACK)
	root.draw_rect(Rect2(0, h - 96, w, 96), Color.BLACK)
	for i in 4:
		var seg := Rect2(20 + i * (w - 40) / 4.0, 24, (w - 40) / 4.0 - 8, 8)
		root.draw_rect(seg, Color(1, 1, 1, 0.25))
		seg.size.x *= 1.0 if i < scene else (t / LENGTHS[i] if i == scene else 0.0)
		root.draw_rect(seg, gold)
	var titles := [a[0], "السلاح", "السرعة", "القوة والدرع"]
	var repair: String = "  •  إصلاح ذاتي %.1f/ث" % s.regen if s.regen > 0.0 else ""
	var subs := ["%s  •  %s" % [a[1], TAGS[k]],
		"%s  —  ضرر %d×%d، تلقيم %.1f ث" % [GUNS[s.gun], s.dmg, shots, s.reload],
		"%d%% من السرعة القياسية" % int(s.speed * 100),
		"صحة %d%s" % [s.hp, repair]]
	var slide := (1.0 - minf(t / 0.4, 1.0)) * 80.0
	text(titles[scene], slide, h - 170, 68, gold)
	text(subs[scene], -slide, h - 120, 30, Color.WHITE)
	if scene == 3:
		var bars := [["الصحة", s.hp / 300.0], ["الضرر", s.dmg * shots / 100.0], ["السرعة", s.speed / 1.8], ["التلقيم", 0.8 / s.reload]]
		for i in 4:
			var y := 90 + i * 48
			root.draw_string(ThemeDB.fallback_font, Vector2(w - 190, y + 20), bars[i][0], HORIZONTAL_ALIGNMENT_RIGHT, 160, 26)
			root.draw_rect(Rect2(w - 510, y, 300, 20), Color(0, 0, 0, 0.6))
			root.draw_rect(Rect2(w - 510, y, 300.0 * clampf(bars[i][1], 0.05, 1.0) * minf(t / 1.2, 1.0), 20), gold)
