extends StaticBody2D

## Oxygen Diffuser: perabot pasif 16x32 px (1x2 tile), collision pejal.
## Fasa ini hanya katalog/placement: tiada logik oxygen atau kuasa lagi.

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")

@onready var sprite = get_node_or_null("Sprite2D")
@onready var area_penderia = get_node_or_null("Area2D")
@onready var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
@onready var butang_tutup = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")

var player_dekat: bool = false

func _ready() -> void:
	add_to_group("Furniture")
	add_to_group("OxygenDiffuser")
	JADUAL.sedia_actual(self)
	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)
	_kemas_kini_warna_visual()
	PowerGridRef.daftar_diffuser(self)

func _exit_tree() -> void:
	PowerGridRef.nyahdaftar_diffuser(self)

func _kemas_kini_warna_visual() -> void:
	if sprite == null:
		return
	if player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		sprite.modulate = Color(0.3, 1.0, 0.3, 1.0)
	else:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _pemain_tempatan(body: Node2D) -> bool:
	if not (body is CharacterBody2D):
		return false
	if body.has_meta("dari_server") and bool(body.get_meta("dari_server", false)):
		return false
	if body.has_meta("id_jauh"):
		return false
	if body.get_meta("local", false):
		return true
	for p in get_tree().get_nodes_in_group("Player"):
		if p == body:
			return true
	return false

func _on_body_entered(body: Node2D) -> void:
	if _pemain_tempatan(body):
		player_dekat = true
		_kemas_kini_warna_visual()

func _on_body_exited(body: Node2D) -> void:
	if _pemain_tempatan(body):
		player_dekat = false
		_kemas_kini_warna_visual()
		if menu_ui: menu_ui.hide()

func _input(event: InputEvent) -> void:
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not player_dekat or area_penderia == null:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if KunciMenuSentuh.dalam_menu(get_node_or_null("CanvasLayer/MenuUI"), pos):
		return
	if not _klik_dalam_kawasan(pos):
		return
	var sentuhan := InputEventScreenTouch.new()
	sentuhan.index = 0
	sentuhan.position = pos
	sentuhan.pressed = true
	_on_area_input_event(get_viewport(), sentuhan, 0)
	get_viewport().set_input_as_handled()

func _klik_dalam_kawasan(pos_skrin: Vector2) -> bool:
	var titik: Vector2 = area_penderia.to_local(get_canvas_transform().affine_inverse() * pos_skrin)
	var ada_bentuk := false
	for anak in area_penderia.get_children():
		if anak is CollisionShape2D and anak.shape is RectangleShape2D:
			ada_bentuk = true
			var jejari: Vector2 = anak.shape.size * 0.5 + Vector2(2.0, 2.0)
			if Rect2(anak.position - jejari, jejari * 2.0).has_point(titik):
				return true
	if ada_bentuk:
		return false
	return titik.length() < 24.0

func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if ada_sentuhan and player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		if not KetukanDunia.mula_tindakan():
			return
		if menu_ui:
			if menu_ui.visible:
				Sfx.mainkan("menu_tutup", -7.0)
			menu_ui.visible = !menu_ui.visible
			if menu_ui.visible:
				KunciMenuSentuh.kunci(menu_ui)
				Sfx.mainkan("menu_cas", -7.0)
		get_viewport().set_input_as_handled()

func _on_butang_tutup_pressed() -> void:
	Sfx.mainkan("menu_tutup", -7.0)
	if menu_ui: menu_ui.hide()

## Resipi: 4 Steel + 2 Raw Silica. Pasif, tiada keperluan elektrik.
static func kos_bina_data() -> Array:
	return [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "jumlah": 4},
		{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "jumlah": 2},
	]

func kos_bina() -> Array:
	var hasil: Array = []
	for d in kos_bina_data():
		hasil.append({
			"id": str(d["id"]),
			"nama": str(d["nama"]),
			"ikon": load(str(d["ikon_path"])),
			"scene_path": str(d["scene_path"]),
			"diperlukan": int(d["jumlah"]),
		})
	return hasil

func _on_butang_demolish_pressed() -> void:
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Oxygen Diffuser?", "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	player_dekat = false
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()
