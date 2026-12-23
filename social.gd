extends CanvasLayer
# الملف الشخصي، الأصدقاء، الفريق، الميكروفون
signal go(room: String)
const Net = preload("res://net.gd")
const ICONS = ["light", "medium", "heavy", "sniper", "skull", "fire", "turbo", "coin"]
var g
var map_id := 0
var playing := false
var inbox := Net.new()
var voice := Net.new()
var panel := PanelContainer.new()
var list := VBoxContainer.new()
var info := Label.new()
var mic := Button.new()
var nick := LineEdit.new()
var friend_code := LineEdit.new()
var room_code := LineEdit.new()
var icon := "medium"
var selected := {}
var online := {}
var requested := {}
var invited := {}
var channel := ""
var me := randi()
var cap: AudioEffectCapture
var mic_player: AudioStreamPlayer
var speakers := {}
var chunk := PackedByteArray()
var pos := 0.0
var tick := 0.0

func _ready() -> void:
	layer = 5
	if not g.data.has("id"):
		g.data.merge({"id": str(100000 + randi() % 900000), "name": "لاعب", "icon": "medium", "friends": {}})
		g.save()
	add_child(inbox)
	add_child(voice)
	inbox.got.connect(on_msg)
	voice.got.connect(on_voice)
	inbox.join("u/" + g.data.id)
	build()
	set_channel("")

func party() -> String:
	return Engine.get_meta("party", "")

func members() -> Dictionary:
	if not Engine.has_meta("members"):
		Engine.set_meta("members", {})
	return Engine.get_meta("members")

func row(v: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	v.add_child(h)
	return h

func btn(parent: Node, text: String, action: Callable, pic := "") -> Button:
	var b := Button.new()
	b.text = text
	if pic != "":
		b.icon = load("res://icon_%s.svg" % pic)
		b.add_theme_constant_override("icon_max_width", 48)
	b.custom_minimum_size = Vector2(90, 64)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func field(parent: Node, f: LineEdit, hint: String, text := "") -> void:
	f.placeholder_text = hint
	f.text = text
	f.custom_minimum_size = Vector2(300, 64)
	parent.add_child(f)

func build() -> void:
	var th := Theme.new()
	th.default_font_size = 28
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.1, 0.15, 0.98)
	bg.set_content_margin_all(20)
	panel.theme = th
	panel.add_theme_stylebox_override("panel", bg)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sc := ScrollContainer.new()
	panel.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	var r := row(v)
	btn(r, "رجوع", panel.hide, "menu")
	r.add_child(info)
	r = row(v)
	field(r, nick, "اسمي", g.data.name)
	btn(r, "حفظ الاسم والأيقونة", save_profile)
	r = row(v)
	icon = g.data.icon
	var group := ButtonGroup.new()
	for i in ICONS:
		var b := btn(r, "", func(): icon = i, i)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == icon
	r = row(v)
	btn(r, "رمزي: %s (نسخ)" % g.data.id, func(): DisplayServer.clipboard_set(g.data.id))
	field(r, friend_code, "رمز الصديق")
	btn(r, "إضافة صديق", request)
	v.add_child(list)
	r = row(v)
	btn(r, "دعوة المحددين للفريق", invite)
	btn(r, "حذف المحددين", remove)
	r = row(v)
	field(r, room_code, "رقم الغرفة", "1234")
	btn(r, "ابدأ مع الفريق", start_party)
	btn(r, "خروج من الفريق", leave)
	r = row(v)
	btn(r, "نسخ كود الحفظ", backup)
	btn(r, "استرجاع من الكود المنسوخ", restore)
	panel.hide()
	add_child(mic)
	mic.theme = th
	mic.toggle_mode = true
	mic.text = "المايك: مغلق"
	mic.size = Vector2(210, 64)
	mic.position = Vector2(get_viewport().get_visible_rect().size.x - 235, 255)
	mic.toggled.connect(set_mic)

func open() -> void:
	panel.show()
	refresh()

func refresh() -> void:
	for c in list.get_children():
		c.queue_free()
	if g.data.friends.is_empty():
		var l := Label.new()
		l.text = "لا يوجد أصدقاء بعد. أرسل رمزك لصديقك."
		list.add_child(l)
	for c in g.data.friends:
		var f: Array = g.data.friends[c]
		var state := "متصل" if Time.get_ticks_msec() - online.get(c, -99999) < 12000 else "غير متصل"
		if members().has(c) or party() == c:
			state += " • في فريقك"
		var b := btn(list, "%s  —  %s" % [f[0], state], func(): pass, f[1])
		b.toggle_mode = true
		b.button_pressed = selected.has(c)
		b.toggled.connect(toggle.bind(c))

func toggle(on: bool, c: String) -> void:
	if on:
		selected[c] = true
	else:
		selected.erase(c)

func save_profile() -> void:
	g.data.name = nick.text.strip_edges().left(16)
	g.data.icon = icon
	g.save()
	info.text = "تم الحفظ ✔"

func send(c: String, kind: String, extra := []) -> void:
	inbox.send_to("u/" + c, [kind, g.data.id, g.data.name, g.data.icon] + extra)

func add(c: String, n: String, pic: String) -> void:
	g.data.friends[c] = [n, pic]
	g.save()
	refresh()

func request() -> void:
	var c := friend_code.text.strip_edges()
	if c.length() != 6 or c == g.data.id:
		info.text = "الرمز 6 أرقام"
		return
	requested[c] = true
	send(c, "req")
	info.text = "أُرسل الطلب (يجب أن يكون صديقك داخل اللعبة)"

func invite() -> void:
	for c in selected:
		invited[c] = true
		send(c, "inv")
	info.text = "أُرسلت الدعوة" if selected else "حدد صديقاً أولاً"

func remove() -> void:
	for c in selected:
		g.data.friends.erase(c)
	selected.clear()
	g.save()
	refresh()

func leave() -> void:
	if party() == g.data.id:
		for c in members():
			send(c, "end")
	elif party() != "":
		send(party(), "leave")
	Engine.set_meta("party", "")
	members().clear()
	set_channel("")
	refresh()

func start_party() -> void:
	if party() != g.data.id or playing:
		info.text = "قائد الفريق يبدأ من القائمة الرئيسية"
		return
	for c in members():
		send(c, "go", [map_id, room_code.text])
	go.emit(room_code.text)

func ask(text: String, yes: Callable) -> void:
	var d := ConfirmationDialog.new()
	d.theme = panel.theme
	d.dialog_text = text
	d.ok_button_text = "قبول"
	d.cancel_button_text = "رفض"
	d.confirmed.connect(yes)
	add_child(d)
	d.popup_centered(Vector2i(640, 220))

func on_msg(d: Array) -> void:
	if d.size() < 4:
		return
	var kind := str(d[0])
	var c := str(d[1])
	var n := str(d[2]).left(16)
	var pic := str(d[3]) if str(d[3]) in ICONS else "medium"
	var friend: bool = g.data.friends.has(c)
	if friend:
		online[c] = Time.get_ticks_msec()
		g.data.friends[c] = [n, pic]
	if kind == "req":
		if friend:
			send(c, "ok")
		else:
			ask("%s يريد إضافتك صديقاً" % n, func():
				add(c, n, pic)
				send(c, "ok"))
	elif kind == "ok" and requested.has(c):
		add(c, n, pic)
	elif not friend:
		return
	elif kind == "inv":
		ask("%s يدعوك إلى فريقه" % n, func():
			leave()
			Engine.set_meta("party", c)
			set_channel("")
			send(c, "acc"))
	elif kind == "acc" and invited.has(c):
		Engine.set_meta("party", g.data.id)
		members()[c] = n
		set_channel("")
		info.text = "%s انضم لفريقك" % n
		refresh()
	elif kind == "leave":
		members().erase(c)
	elif kind == "end" and c == party():
		Engine.set_meta("party", "")
		set_channel("")
	elif kind == "go" and c == party() and d.size() == 6 and not playing:
		if int(d[4]) == map_id:
			go.emit(str(d[5]))
		else:
			Engine.set_meta("map", int(d[4]) % 4)
			Engine.set_meta("go", str(d[5]))
			get_tree().reload_current_scene()

func match_started(room: String) -> void:
	playing = true
	panel.hide()
	set_channel(room)

# الصوت: قناة الفريق، وإلا قناة الغرفة
func set_channel(room: String) -> void:
	var want := "p" + party() if party() != "" else room
	if want == channel:
		return
	channel = want
	voice.ws.close()
	voice.active = false
	if channel != "":
		voice.join("voice/" + channel)

func set_mic(on: bool) -> void:
	mic.text = "المايك: يعمل" if on else "المايك: مغلق"
	if mic_player:
		mic_player.queue_free()
		mic_player = null
	if not on:
		return
	OS.request_permission("RECORD_AUDIO")
	var i := AudioServer.get_bus_index("Mic")
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Mic")
		AudioServer.set_bus_mute(i, true)
		AudioServer.add_bus_effect(i, AudioEffectCapture.new())
	cap = AudioServer.get_bus_effect(i, 0)
	cap.clear_buffer()
	mic_player = AudioStreamPlayer.new()
	mic_player.stream = AudioStreamMicrophone.new()
	mic_player.bus = "Mic"
	add_child(mic_player)
	mic_player.play()

func _process(delta: float) -> void:
	tick -= delta
	if tick <= 0.0:
		tick = 5.0
		if not inbox.active:
			inbox.join("u/" + g.data.id)
		if channel != "" and not voice.active:
			voice.join("voice/" + channel)
		for c in g.data.friends:
			send(c, "ping")
		if panel.visible:
			refresh()
	if not mic.button_pressed or cap == null:
		return
	var frames := cap.get_buffer(cap.get_frames_available())
	var step := AudioServer.get_mix_rate() / 8000.0
	while pos < frames.size():
		chunk.append(int(clampf(frames[int(pos)].x * 2.0, -1.0, 1.0) * 127.0) + 128)
		pos += step
	pos -= frames.size()
	if chunk.size() >= 800:
		for b in chunk:
			if absi(b - 128) > 4:
				voice.send(["v", me, chunk])
				break
		chunk = PackedByteArray()

func on_voice(d: Array) -> void:
	if d.size() != 3 or str(d[0]) != "v" or d[1] == me or not d[2] is PackedByteArray:
		return
	if not speakers.has(d[1]):
		var p := AudioStreamPlayer.new()
		var s := AudioStreamGenerator.new()
		s.mix_rate = 8000.0
		s.buffer_length = 0.6
		p.stream = s
		add_child(p)
		p.play()
		speakers[d[1]] = p
	var out: AudioStreamGeneratorPlayback = speakers[d[1]].get_stream_playback()
	for b in d[2]:
		if out.can_push_buffer(1):
			var x: float = (b - 128) / 127.0
			out.push_frame(Vector2(x, x))

func backup() -> void:
	DisplayServer.clipboard_set(Marshalls.variant_to_base64(g.data))
	info.text = "نُسخ الكود. الصقه في مكان آمن"

func restore() -> void:
	var d = Marshalls.base64_to_variant(DisplayServer.clipboard_get().strip_edges())
	if d is Dictionary and d.has("coins") and d.has("own"):
		g.data.merge(d, true)
		g.save()
		get_tree().reload_current_scene()
	else:
		info.text = "الكود غير صحيح"
