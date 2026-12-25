extends RefCounted

## Dialog pengesahan kecil untuk tindakan yang memusnahkan sesuatu, contohnya
## "Cancel" pada kad rancangan dan "Demolish" pada panel perabot.
##
## Rupa ikut TemaPerabot: latar gelap lutsinar + kad navy berbirik cyan, tajuk,
## mesej dan dua butang (tidak / ya) yang sama saiz.
##
## Guna:
##   DialogSahkan.tanya(self, "DEMOLISH", "Demolish this furniture?",
##       "Demolish", _roboh_sekarang)
## bila_ya ialah Callable tanpa argumen; ia dipanggil hanya selepas pemain
## menekan butang ya. Butang tidak menutup dialog tanpa berbuat apa-apa.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
## Lapisan dialog: lebih tinggi daripada semua panel UI (LapisanPanelUI.LAPIS_PANEL)
## supaya dialog sentiasa di atas.
const LAPIS_DIALOG: int = LapisanPanelUI.LAPIS_DIALOG
const NAMA_NOD: String = "DialogSahkan"

## Isi dialog. Node sendiri yang mengurus butang, jadi tiada Callable ber-bind
## kepada perabot/rancangan yang mungkin dibuang.
class KadSahkan extends Control:
	var bila_ya: Callable

	func bina(tajuk: String, mesej: String, teks_ya: String, fungsi_ya: Callable, teks_tidak: String, bunyi_craft: bool = false) -> void:
		bila_ya = fungsi_ya
		mouse_filter = Control.MOUSE_FILTER_STOP

		var dim := ColorRect.new()
		dim.color = Color(0.0, 0.0, 0.0, 0.6)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(dim)

		var pusat := CenterContainer.new()
		pusat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pusat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pusat)

		var kad := PanelContainer.new()
		kad.name = "KadSahkan"
		kad.custom_minimum_size = Vector2(210.0, 0.0)
		kad.mouse_filter = Control.MOUSE_FILTER_STOP
		TemaPerabot.pasang(kad)
		pusat.add_child(kad)

		var susun := VBoxContainer.new()
		susun.add_theme_constant_override("separation", 6)
		kad.add_child(susun)

		var label_tajuk := Label.new()
		label_tajuk.text = tajuk
		label_tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label_tajuk.add_theme_font_size_override("font_size", 11)
		susun.add_child(label_tajuk)

		var label_mesej := Label.new()
		label_mesej.text = mesej
		label_mesej.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label_mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label_mesej.add_theme_font_size_override("font_size", 9)
		label_mesej.add_theme_color_override("font_color", Color(0.62, 0.78, 0.88, 1.0))
		susun.add_child(label_mesej)

		var baris := HBoxContainer.new()
		baris.add_theme_constant_override("separation", 6)
		susun.add_child(baris)

		var butang_tidak := Button.new()
		butang_tidak.text = teks_tidak
		butang_tidak.focus_mode = Control.FOCUS_NONE
		butang_tidak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		butang_tidak.pressed.connect(_tekan_tidak)
		baris.add_child(butang_tidak)

		var butang_ya := Button.new()
		butang_ya.text = teks_ya
		butang_ya.focus_mode = Control.FOCUS_NONE
		butang_ya.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		butang_ya.pressed.connect(_tekan_ya)
		baris.add_child(butang_ya)

		# Bunyi tekan: bunyi craft untuk dialog perabot craft, klik biasa untuk yang lain.
		if bunyi_craft and Sfx.has_method("pasang_klik_craft"):
			Sfx.pasang_klik_craft(kad)
		else:
			Sfx.pasang_klik(kad)

	# Pemain batalkan: tutup dialog, tiada tindakan lain.
	func _tekan_tidak() -> void:
		_tutup()

	# Pemain sahkan: tutup dialog dahulu, kemudian jalankan tindakan sebenar.
	func _tekan_ya() -> void:
		_tutup()
		if bila_ya.is_valid():
			bila_ya.call()

	# Buang lapisan dialog sekali (CanvasLayer induk), bukan KadSahkan sahaja,
	# supaya tiada lapisan kosong tertinggal pada perabot/rancangan.
	func _tutup() -> void:
		var ibu := get_parent()
		if ibu is CanvasLayer:
			ibu.queue_free()
		else:
			queue_free()


## Buka dialog pengesahan pada ibu (perabot/rancangan). Satu dialog sahaja
## untuk setiap ibu; permintaan baharu menggantikan dialog sedia ada.
static func tanya(ibu: Node, tajuk: String, mesej: String, teks_ya: String, bila_ya: Callable, teks_tidak: String = "Cancel", bunyi_craft: bool = false) -> void:
	if ibu == null or not is_instance_valid(ibu):
		return
	var lama := ibu.get_node_or_null(NAMA_NOD)
	if lama != null:
		lama.queue_free()

	var lapis := CanvasLayer.new()
	lapis.name = NAMA_NOD
	lapis.layer = LAPIS_DIALOG
	ibu.add_child(lapis)

	var kad := KadSahkan.new()
	lapis.add_child(kad)
	kad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kad.bina(tajuk, mesej, teks_ya, bila_ya, teks_tidak, bunyi_craft)
