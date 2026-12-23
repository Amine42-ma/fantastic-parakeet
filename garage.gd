extends Control
# المرآب: دبابات، تطوير، شكل، عدة
signal changed
signal demo

# الاسم، الصنف، السعر، الصحة، السرعة، الضرر، التلقيم، الحجم، الأيقونة، السلاح
# السلاح: 0 عادي، 1 فوهة ثقيلة، 2 طويل، 3 مزدوج، 4 صواريخ
const TANKS = [["الصقر", "متوسط", 0, 100, 1.0, 25, 1.5, 1.0, "medium", 0],
	["الفهد", "خفيف", 900, 80, 1.35, 20, 1.1, 0.88, "light", 0],
	["الجبل", "ثقيل", 2500, 170, 0.75, 35, 2.2, 1.12, "heavy", 1],
	["العقرب", "قناص", 4000, 110, 0.9, 55, 2.8, 1.0, "sniper", 2],
	["الذئب", "كشاف", 5000, 95, 1.5, 22, 0.8, 0.85, "light", 0],
	["النمر", "هجومي", 6500, 140, 1.1, 34, 1.4, 1.02, "medium", 1],
	["الصاعقة", "مزدوج", 8000, 130, 1.0, 22, 1.7, 1.05, "fire", 3],
	["الدب", "حصن", 10000, 240, 0.65, 42, 2.4, 1.2, "heavy", 1],
	["البركان", "صواريخ", 12000, 150, 0.85, 26, 2.6, 1.1, "skull", 4],
	["التنين", "أسطوري", 15000, 220, 1.15, 34, 1.6, 1.15, "fire", 3]]
const UPS = ["المدفع", "المحرك", "الدرع", "الملقّم", "سرعة القذيفة", "إصلاح ذاتي"]
const COLORS = [["أصلي", Color(1, 1, 1)], ["زيتي", Color(0.55, 0.75, 0.35)], ["رملي", Color(1.5, 1.15, 0.7)],
	["أزرق", Color(0.4, 0.65, 1.5)], ["أحمر", Color(1.5, 0.35, 0.3)], ["أسود", Color(0.25, 0.25, 0.28)],
	["ثلجي", Color(1.9, 2.0, 2.1)], ["ذهبي", Color(1.9, 1.35, 0.3)]]
const PARTS = ["دروع جانبية", "براميل وقود", "علم", "كشافات", "رشاش علوي"]
const SHELLS = [["برتقالي", Color(1.0, 0.65, 0.15)], ["أزرق", Color(0.2, 0.7, 1.0)], ["أخضر", Color(0.3, 1.0, 0.3)], ["بنفسجي", Color(0.8, 0.3, 1.0)]]
const KITS = [["عدة إصلاح", 200, "repair"], ["توربو", 150, "turbo"]]
const RANKS = ["مجند", "عريف", "رقيب", "ملازم", "نقيب", "رائد", "عقيد", "جنرال"]
const TABS = ["الدبابات", "التطوير", "الشكل", "العدة"]
var data := {"coins": 1000, "xp": 0, "sel": 0, "own": [0], "ups": {}, "kits": [2, 2], "color": 0, "acc": [], "shell": 0}
var box := VBoxContainer.new()
var tab := 0
var view := 0

func _init() -> void:
	var f := FileAccess.open("user://save.dat", FileAccess.READ)
	if f:
		var d = f.get_var()
		if d is Dictionary:
			data.merge(d, true)

func _ready() -> void:
	view = data.sel
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	rebuild()

func save() -> void:
	var f := FileAccess.open("user://save.dat", FileAccess.WRITE)
	if f:
		f.store_var(data)

func level(i: int, t := -1) -> int:
	return data.ups.get("%d_%d" % [data.sel if t < 0 else t, i], 0)

func stats(t := -1) -> Dictionary:
	var k: int = data.sel if t < 0 else t
	var a: Array = TANKS[k]
	return {"hp": int(a[3] * (1.0 + 0.08 * level(2, k))), "speed": a[4] * (1.0 + 0.04 * level(1, k)),
		"dmg": int(a[5] * (1.0 + 0.08 * level(0, k))), "reload": a[6] * (1.0 - 0.04 * level(3, k)),
		"shot": 1.0 + 0.06 * level(4, k), "regen": 0.6 * level(5, k), "gun": a[9]}

func reward(coins: int, xp: int) -> void:
	data.coins += coins
	data.xp += xp
	save()

func look() -> Array:
	return [view, data.color, data.acc]

static func part(to: Node3D, list: Array, mesh: PrimitiveMesh, col: Color, pos: Vector3, rot := Vector3.ZERO, glow := false) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.4
	m.roughness = 0.6
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	to.add_child(mi)
	list.append(mi)

static func cyl(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	return m

static func cube(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m

static func dress(hull: Node3D, turret: Node3D, style: Array) -> void:
	if style.size() < 3 or not style[2] is Array:
		return
	var k := clampi(int(style[0]), 0, TANKS.size() - 1)
	var tint: Color = COLORS[clampi(int(style[1]), 0, COLORS.size() - 1)][1]
	for old in hull.get_meta("parts", []):
		old.free()
	var list := []
	hull.scale = Vector3.ONE * TANKS[k][7]
	for mi in hull.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is PrimitiveMesh:
			continue
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			if src is BaseMaterial3D:
				var c: BaseMaterial3D = src.duplicate()
				c.albedo_color *= tint
				mi.set_surface_override_material(s, c)
	var body := Color(0.3, 0.36, 0.22) * tint
	body.a = 1.0
	var dark := Color(0.09, 0.09, 0.1)
	var along_x := Vector3(0, 0, PI / 2)
	match int(TANKS[k][9]):
		1:
			part(turret, list, cyl(0.27, 0.7), dark, Vector3(5.0, 2.2, 0), along_x)
		2:
			part(turret, list, cyl(0.12, 2.2), dark, Vector3(6.1, 2.2, 0), along_x)
			part(turret, list, cyl(0.22, 0.4), dark, Vector3(7.2, 2.2, 0), along_x)
		3:
			for z in [-0.42, 0.42]:
				part(turret, list, cyl(0.13, 3.8), dark, Vector3(3.3, 2.2, z), along_x)
		4:
			for z in [-1.45, 1.45]:
				part(turret, list, cube(Vector3(1.8, 0.6, 0.55)), body, Vector3(0, 2.9, z))
				part(turret, list, cube(Vector3(0.12, 0.4, 0.4)), Color(1, 0.2, 0.1), Vector3(0.95, 2.9, z), Vector3.ZERO, true)
	for p in style[2]:
		match int(p):
			0:
				for z in [-1.93, 1.93]:
					for x in [-2.1, 0.0, 2.1]:
						part(hull, list, cube(Vector3(2.0, 0.7, 0.12)), body, Vector3(x, 1.15, z))
			1:
				for y in [1.25, 1.95]:
					part(hull, list, cyl(0.34, 2.6), Color(0.35, 0.2, 0.12), Vector3(-3.95, y, 0), Vector3(PI / 2, 0, 0))
			2:
				part(turret, list, cyl(0.04, 2.6), dark, Vector3(-1.8, 4.2, 0.6))
				part(turret, list, cube(Vector3(1.1, 0.65, 0.04)), COLORS[maxi(int(style[1]), 0) % COLORS.size()][1].clamp(), Vector3(-2.35, 5.15, 0.6), Vector3.ZERO, true)
			3:
				for z in [-1.25, 1.25]:
					var lamp := SphereMesh.new()
					lamp.radius = 0.18
					lamp.height = 0.36
					part(hull, list, lamp, Color(1.0, 0.95, 0.7), Vector3(3.55, 1.55, z), Vector3.ZERO, true)
			4:
				part(turret, list, cube(Vector3(0.6, 0.3, 0.3)), dark, Vector3(-0.3, 4.4, 0.35))
				part(turret, list, cyl(0.07, 1.4), dark, Vector3(0.65, 4.45, 0.35), along_x)
	hull.set_meta("parts", list)

func row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(h)
	return h

func button(parent: Node, text: String, action: Callable, on := true, icon := "", w := 190) -> void:
	var b := Button.new()
	b.text = text
	if icon != "":
		b.icon = load("res://icon_%s.svg" % icon)
		b.add_theme_constant_override("icon_max_width", 44)
	b.add_theme_font_size_override("font_size", 23)
	b.custom_minimum_size = Vector2(w, 68)
	b.disabled = not on
	b.pressed.connect(action)
	parent.add_child(b)

func rebuild() -> void:
	for c in box.get_children():
		c.queue_free()
	var s := stats(view)
	var a: Array = TANKS[view]
	var shots: int = 2 if a[9] == 3 else (3 if a[9] == 4 else 1)
	var power := int(s.hp + s.dmg * shots * 4.0 / s.reload + s.speed * 60.0)
	var head := Label.new()
	head.text = "%s  •  %d ذهبية  •  %s (%s) %d/%d  •  القوة %d\nصحة %d  •  ضرر %d×%d  •  سرعة %d%%  •  تلقيم %.1f ث" % [RANKS[mini(int(data.xp) / 300, 7)], data.coins, a[0], a[1], view + 1, TANKS.size(), power, s.hp, s.dmg, shots, int(s.speed * 100), s.reload]
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	head.add_theme_constant_override("outline_size", 8)
	head.add_theme_color_override("font_outline_color", Color.BLACK)
	box.add_child(head)
	var r := row()
	for i in TABS.size():
		button(r, TABS[i], open_tab.bind(i), i != tab)
	button(r, "رجوع", close, true, "menu")
	r = row()
	var owned: bool = view in data.own
	match tab:
		0:
			button(r, "◀ السابقة", browse.bind(-1))
			var state: String = "✔ مختارة" if view == data.sel else ("اختيار" if owned else "شراء %d" % a[2])
			button(r, state, select, view != data.sel and (owned or data.coins >= a[2]), a[8], 320)
			button(r, "التالية ▶", browse.bind(1))
			button(r, "▶ شاهد القدرات", demo.emit, true, "", 260)
		1:
			for i in UPS.size():
				if i == 3:
					r = row()
				var l := level(i, view)
				var price := 300 * (l + 1)
				button(r, "%s %d/10\n%s" % [UPS[i], l, "الأقصى" if l >= 10 else str(price)], upgrade.bind(i), owned and l < 10 and data.coins >= price, "up", 300)
		2:
			for i in COLORS.size():
				button(r, ("✔ " if i == data.color else "") + COLORS[i][0], paint_color.bind(i), true, "", 130)
			r = row()
			for i in PARTS.size():
				button(r, ("✔ " if i in data.acc else "") + PARTS[i], toggle_part.bind(i), true, "", 185)
			button(r, "القذيفة: " + SHELLS[data.shell][0], next_shell, true, "", 230)
		3:
			for i in 2:
				button(r, "%s ×%d\nشراء %d" % [KITS[i][0], data.kits[i], KITS[i][1]], buy.bind(i), data.coins >= KITS[i][1], KITS[i][2], 300)

func done() -> void:
	save()
	rebuild()
	changed.emit()

func open_tab(i: int) -> void:
	tab = i
	rebuild()

func browse(step: int) -> void:
	view = wrapi(view + step, 0, TANKS.size())
	done()

func select() -> void:
	if not view in data.own:
		data.coins -= TANKS[view][2]
		data.own.append(view)
	data.sel = view
	done()

func upgrade(i: int) -> void:
	var l := level(i, view)
	data.coins -= 300 * (l + 1)
	data.ups["%d_%d" % [view, i]] = l + 1
	done()

func paint_color(i: int) -> void:
	data.color = i
	done()

func toggle_part(i: int) -> void:
	if i in data.acc:
		data.acc.erase(i)
	else:
		data.acc.append(i)
	done()

func next_shell() -> void:
	data.shell = (data.shell + 1) % SHELLS.size()
	done()

func buy(i: int) -> void:
	data.coins -= KITS[i][1]
	data.kits[i] += 1
	done()

func close() -> void:
	view = data.sel
	hide()
	changed.emit()
