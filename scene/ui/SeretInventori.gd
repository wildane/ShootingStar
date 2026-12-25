extends RefCounted

## Logik seret kongsi untuk SEMUA panel inventori (Storage, kapal, beg,
## Player Inventory). Satu salinan sahaja: ikon terapung, jarak mula seret,
## sorotan sasaran dan pengendalian input tetikus/sentuh adalah sama seperti
## Storage asal.

const JARAK_SERET: float = 12.0
const WARNA_SOROT_SASAR: Color = Color(0.42, 0.95, 1, 0.32)
const WARNA_BINGKAI_SASAR: Color = Color(0.55, 0.98, 1, 1.0)

var slot_ditekan = null
var titik_mula: Vector2 = Vector2.ZERO
var seret_aktif: bool = false
var lapisan: Control = null
var hantu: Control = null
var hantu_ikon: TextureRect = null
var hantu_jumlah: Label = null
var sorotan: Panel = null
var ukuran_slot: float = 32.0

var _semak_sasaran: Callable = Callable()
var _lepas: Callable = Callable()
var _mula: Callable = Callable()

## Sediakan lapisan bantuan sekali. `induk` mesti CanvasLayer atau Control
## penuh skrin yang menempatkan panel. `semak_sasaran(slot, pos) -> Rect2`
## memulangkan kawasan sasaran yang sah untuk disorot.
func pasang(induk: Node, saiz_slot: float, semak_sasaran: Callable,
		lepas: Callable, mula: Callable = Callable()) -> void:
	if induk == null:
		return
	_semak_sasaran = semak_sasaran
	_lepas = lepas
	_mula = mula
	ukuran_slot = saiz_slot
	if is_instance_valid(lapisan) and lapisan.get_parent() == induk:
		set_ukuran_slot(saiz_slot)
		return
	if is_instance_valid(lapisan):
		lapisan.queue_free()
	_bina_lapisan(induk)

func _bina_lapisan(induk: Node) -> void:
	lapisan = Control.new()
	lapisan.name = "LapisanSeret"
	lapisan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sentiasa di atas panel inventori (Player Inventory guna z_index = 10)
	# supaya ikon terapung dan sorotan sasaran tidak tertutup panel.
	lapisan.z_index = 4096
	lapisan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	induk.add_child(lapisan)

	sorotan = Panel.new()
	sorotan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sorotan.visible = false
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = WARNA_SOROT_SASAR
	gaya.border_color = WARNA_BINGKAI_SASAR
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(3)
	sorotan.add_theme_stylebox_override("panel", gaya)
	lapisan.add_child(sorotan)

	hantu = Control.new()
	hantu.name = "HantuIkon"
	hantu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hantu.size = _saiz_hantu()
	hantu.modulate = Color(1.0, 1.0, 1.0, 0.9)
	hantu.visible = false
	lapisan.add_child(hantu)

	hantu_ikon = TextureRect.new()
	hantu_ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hantu_ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hantu_ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hantu_ikon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hantu.add_child(hantu_ikon)

	hantu_jumlah = Label.new()
	hantu_jumlah.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hantu_jumlah.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hantu_jumlah.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hantu_jumlah.add_theme_font_size_override("font_size", 9)
	hantu_jumlah.add_theme_color_override("font_outline_color", Color.BLACK)
	hantu_jumlah.add_theme_constant_override("outline_size", 4)
	hantu_jumlah.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hantu.add_child(hantu_jumlah)

func _saiz_hantu() -> Vector2:
	return Vector2(ukuran_slot, ukuran_slot) + Vector2(6.0, 6.0)

func set_ukuran_slot(saiz: float) -> void:
	ukuran_slot = saiz
	if is_instance_valid(hantu):
		hantu.size = _saiz_hantu()

## Naikkan lapisan bantuan di atas panel (panel dipanggil move_to_front semasa
## dibuka, jadi lapisan perlu dinaikkan semula selepas itu).
func angkat_lapisan() -> void:
	if is_instance_valid(lapisan) and lapisan.get_parent() != null:
		lapisan.move_to_front()

func tekan(slot, pos_tempatan: Vector2) -> void:
	slot_ditekan = slot
	if is_instance_valid(slot):
		titik_mula = slot.get_global_transform() * pos_tempatan
	seret_aktif = false

## Kendalikan gerakan/lepas semasa slot ditekan. Pulangkan true jika event
## digunakan oleh seretan pada panel ini.
func kendalikan(event: InputEvent) -> bool:
	if slot_ditekan == null:
		return false
	var pos := Vector2.ZERO
	var bergerak: bool = false
	var tamat: bool = false

	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		pos = event.position
		bergerak = true
	elif event is InputEventScreenDrag:
		pos = event.position
		bergerak = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed:
		pos = event.position
		tamat = true
	elif event is InputEventScreenTouch and not event.pressed:
		pos = event.position
		tamat = true
	else:
		return false

	if bergerak:
		if not seret_aktif and pos.distance_to(titik_mula) > JARAK_SERET:
			mula()
		if seret_aktif:
			gerak(pos)
		return true

	var slot = slot_ditekan
	var seret: bool = seret_aktif
	selesai()
	if _lepas.is_valid():
		_lepas.call(slot, pos, seret)
	return true

func mula() -> void:
	if not is_instance_valid(slot_ditekan):
		return
	if not is_instance_valid(hantu) and lapisan != null:
		return
	if not is_instance_valid(hantu):
		return
	seret_aktif = true
	var data = slot_ditekan.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		data = {}
	var ikon = data.get("ikon")
	hantu_ikon.visible = ikon is Texture2D
	hantu_ikon.texture = ikon if ikon is Texture2D else null
	hantu_jumlah.text = str(int(data.get("kuantiti", 0)))
	hantu.visible = true
	if _mula.is_valid():
		_mula.call(slot_ditekan)

## Ikon therapung mengikut hujung jari/tetikus dan sorotan sasaran dikemas kini
## dengan bentuk yang sama seperti Storage.
func gerak(pos: Vector2) -> void:
	if is_instance_valid(hantu):
		hantu.global_position = pos - hantu.size * 0.5 - Vector2(0, 20)
	if not is_instance_valid(sorotan):
		return
	var kotak := Rect2()
	if _semak_sasaran.is_valid():
		kotak = _semak_sasaran.call(slot_ditekan, pos)
	if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
		sorotan.visible = false
		return
	sorotan.global_position = kotak.position
	sorotan.size = kotak.size
	sorotan.visible = true

## Lepas atau batal seretan: keadaan dan semua bantuan visual dikosongkan.
func selesai() -> void:
	slot_ditekan = null
	seret_aktif = false
	if is_instance_valid(hantu):
		hantu.visible = false
	if is_instance_valid(sorotan):
		sorotan.visible = false
