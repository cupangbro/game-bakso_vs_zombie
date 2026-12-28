extends Window
## Kontrol host di jendela terpisah, supaya tidak ikut tersiar. F3 menampilkan atau menyembunyikan.

signal action(name: String)
signal voice_settings(key: String, voice_id: String)
signal voice_test
signal block_requested(user_id: String, blocked: bool)

const GameSim := preload("res://core/game_sim.gd")
const CONFIRM_TIME := 3.0
const RECENT := 8
const KEY_SAVED := "Kunci API tersimpan"

var _buttons := {}
var _status: Label
var _people: VBoxContainer
var _people_key := ""
var _confirm := 0.0
var _confirm_name := ""
var _key_field: LineEdit
var _voice_field: LineEdit


func _init() -> void:
	title = "Panel Host - jangan ditangkap OBS"
	size = Vector2i(460, 960)
	min_size = Vector2i(400, 600)
	close_requested.connect(hide)


func _ready() -> void:
	var back := PanelContainer.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	back.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	_add_button(column, "stop", 70, 24)
	for name in ["pause", "mute", "comments", "gift", "quality", "reset", "erase"]:
		_add_button(column, name, 44, 18)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_add_voice_settings(column)
	var heading := Label.new()
	heading.text = "Penonton terakhir"
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_people = VBoxContainer.new()
	_people.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_people)


## Kunci diketik di sini, bukan di chat, dan kolomnya langsung dikosongkan setelah disimpan.
func _add_voice_settings(column: VBoxContainer) -> void:
	_key_field = LineEdit.new()
	_key_field.secret = true
	column.add_child(_key_field)
	_voice_field = LineEdit.new()
	_voice_field.placeholder_text = "Tautan atau ID suara Fish Audio"
	column.add_child(_voice_field)
	var row := HBoxContainer.new()
	column.add_child(row)
	var save := Button.new()
	save.text = "Simpan suara"
	save.pressed.connect(func() -> void:
		var has_key := not _key_field.text.is_empty() or _key_field.placeholder_text == KEY_SAVED
		voice_settings.emit(_key_field.text, _voice_field.text)
		show_voice_settings(_voice_field.text, has_key))
	var test := Button.new()
	test.text = "Coba suara"
	test.pressed.connect(func() -> void: voice_test.emit())
	for button: Button in [save, test]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)


func show_voice_settings(voice_id: String, has_key: bool) -> void:
	_key_field.clear()
	_key_field.placeholder_text = KEY_SAVED if has_key else "Kunci API Fish Audio"
	_voice_field.text = voice_id


func _add_button(parent: Node, name: String, height: int, font_size: int) -> void:
	var button := Button.new()
	button.name = name
	button.custom_minimum_size.y = height
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.pressed.connect(_press.bind(name))
	parent.add_child(button)
	_buttons[name] = button


## Tombol yang menghapus sesuatu perlu ditekan dua kali.
func _press(name: String) -> void:
	if name in ["reset", "erase"] and (_confirm <= 0.0 or _confirm_name != name):
		_confirm = CONFIRM_TIME
		_confirm_name = name
		return
	_confirm = 0.0
	action.emit(name)


## state: stopped, paused, muted, comments, voice, line, waiting; people: [{user_id, name, blocked}]
func refresh(sim: GameSim, state: Dictionary, people: Array[Dictionary], delta: float) -> void:
	_confirm = maxf(0.0, _confirm - delta)
	_buttons.stop.text = "LANJUTKAN SIARAN" if state.stopped else "STOP DARURAT"
	_buttons.stop.modulate = Color(0.6, 1.0, 0.6) if state.stopped else Color(1.0, 0.55, 0.5)
	_buttons.pause.text = "Lanjutkan permainan" if state.paused else "Jeda permainan"
	_buttons.pause.disabled = state.stopped
	_buttons.mute.text = "Narator: BISU" if state.muted else "Narator: bicara"
	_buttons.comments.text = "Baca komentar: ya" if state.comments else "Baca komentar: tidak"
	_buttons.gift.text = "Efek gift: mati" if not sim.gift_enabled else ("Efek gift: UJI TEMPUR (simulator)" if sim.gift_combat else "Efek gift: visual saja")
	_buttons.quality.text = "Kualitas gambar: %s" % state.quality
	var asking := _confirm_name if _confirm > 0.0 else ""
	_buttons.reset.text = "Tekan lagi: kampung mulai dari awal" if asking == "reset" else "Sesi baru"
	_buttons.erase.text = "Tekan lagi: hapus SEMUA tingkat dan rekor" if asking == "erase" else "Hapus semua progres"
	_status.text = "%s\nGelombang %d, kesulitan %d%%\nTembok %d, prajurit %d, markas %d, antre %d\nNarator: %s, %d menunggu%s\nProgres: %s" % [
		GameSim.PHASE_NAMES[sim.phase], sim.wave_number, sim.difficulty.percent, sim.wall_hp, sim.soldiers.size(), sim.base.size(),
		sim.pending.size() + sim.customers.size(), state.voice, state.waiting,
		"\n\"%s\"" % state.line if state.line != "" else "", state.saving]
	var key := str(people)
	if key == _people_key:
		return
	_people_key = key
	for child in _people.get_children():
		child.queue_free()
	for person in people:
		var button := Button.new()
		button.text = ("Buka blokir %s" if person.blocked else "Blokir %s") % person.name
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: block_requested.emit(person.user_id, not person.blocked))
		_people.add_child(button)
