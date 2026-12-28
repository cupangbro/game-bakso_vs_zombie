extends PanelContainer
## Tombol simulator untuk operator. F1 menyembunyikan panel agar tampilan bersih.

signal action(name: String)

var _taps: Button

const ACTIONS := [
	["taps", ""], ["attack", "Semua tap sekali"],
	["join1", "+1 penonton"], ["join10", "+10 penonton"], ["join100", "+100 penonton"],
	["like5", "5 like"], ["like100", "100 like"], ["like100k", "100.000 like"],
	["likeA1", "Akbar 1 like"], ["likeA19", "Akbar 19 like"], ["likeB20", "Sari 20 like"],
	["comment", "Komentar biasa"], ["badcomment", "Komentar kotor"], ["gift", "Gift (visual)"], ["again", "Semua pesan lagi"], ["auto", "Penonton otomatis"], ["crowd", "10.000 penonton"],
	["tapA", "Akbar tap"], ["chatA", "Akbar \"serang\""], ["tapB", "Sari tap"], ["chatB", "Sari \"serang\""],
	["giftA_mawar", "Akbar gift 10 dtk"], ["giftA_donat", "Akbar Donat 20 dtk"], ["giftA_galaksi", "Akbar gift 30 dtk"],
	["giftB_mawar", "Sari gift 10 dtk"], ["giftB_donat", "Sari Donat 20 dtk"], ["giftB_galaksi", "Sari gift 30 dtk"],
	["wave", "Mulai gelombang"], ["heavy", "Ke gelombang berat"], ["breach", "Runtuhkan tembok"],
	["troll", "Panggil troll"], ["pause", "Jeda / lanjut"], ["speed", "Kecepatan 1x/4x"], ["reset", "Sesi baru"],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var grid := GridContainer.new()
	grid.columns = 4
	add_child(grid)
	for item in ACTIONS:
		var button := Button.new()
		button.text = item[1]
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 62
		button.add_theme_font_size_override("font_size", 25)
		button.pressed.connect(func() -> void: action.emit(item[0]))
		grid.add_child(button)
		if item[0] == "taps":
			_taps = button
	show_taps(false)


func show_taps(on: bool) -> void:
	_taps.text = "Tap otomatis: %s" % ("NYALA" if on else "mati")
	_taps.modulate = Color(0.6, 1.0, 0.6) if on else Color(1.0, 0.85, 0.4)
