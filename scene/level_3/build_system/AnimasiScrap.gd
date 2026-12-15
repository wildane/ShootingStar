extends Node2D

## Animasi scrap kapal musnah: bar kemajuan merah di atas kapal dan bunyi kerja
## roboh sepanjang kerja. Sama macam kerja nyahbina dinding/perabot: pemain
## berhenti (kumpulan AksiSekatGerak) sehingga bar penuh.
##
## Kapal hanya hilang dan bahan 10% dipulangkan oleh SpaceshipActual selepas
## isyarat selesai dihantar.

signal selesai

## Masa kerja scrap, sama dengan masa bina/roboh dinding dan perabot.
const MASA: float = 0.9
## Ketukan bunyi kerja diulang setiap jarak ini selagi kerja berjalan.
const JARAK_BUNYI_KERJA: float = 0.26
const ISIPADU_BUNYI_KERJA: float = -7.0
const ISIPADU_BUNYI_SIAP: float = -3.0

const LEBAR: float = 16.0
const TINGGI: float = 3.0

var kemajuan: float = 0.0
var _masa_bunyi: float = 0.0


func _ready() -> void:
	z_index = 55
	add_to_group(&"AksiSekatGerak")
	_bunyi("roboh", ISIPADU_BUNYI_KERJA)


func _process(delta: float) -> void:
	kemajuan = clampf(kemajuan + delta / MASA, 0.0, 1.0)
	_masa_bunyi -= delta
	if _masa_bunyi <= 0.0 and kemajuan < 1.0:
		_masa_bunyi = JARAK_BUNYI_KERJA
		_bunyi("roboh", ISIPADU_BUNYI_KERJA)
	queue_redraw()
	if kemajuan >= 1.0:
		set_process(false)
		_bunyi("roboh_siap", ISIPADU_BUNYI_SIAP)
		remove_from_group(&"AksiSekatGerak")
		selesai.emit()
		queue_free()


func _draw() -> void:
	var asas := Rect2(Vector2(-LEBAR * 0.5, 0.0), Vector2(LEBAR, TINGGI))
	draw_rect(asas, Color(0.10, 0.03, 0.05, 0.85))
	var isi := Rect2(asas.position, Vector2(LEBAR * clampf(kemajuan, 0.0, 1.0), TINGGI))
	draw_rect(isi, Color(1.0, 0.35, 0.35, 0.95))


func _bunyi(nama: String, isipadu_db: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di(nama, global_position, isipadu_db)
