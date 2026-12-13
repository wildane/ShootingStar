extends Node2D

## Animasi baiki perabot, sama macam kerja baiki dinding/lantai: bar kemajuan
## kecil di atas perabot dan ketukan bunyi sepana sepanjang kerja.
##
## Nod ini anak kepada perabot yang sedang dibaiki, jadi ia hilang sendiri bila
## perabot dimusnahkan. Bahan sudah ditolak sebelum animasi bermula; HP hanya
## dipulihkan oleh RepairStruktur.selesaikan_baiki() selepas animasi tamat.

## Isyarat bila kerja baiki selesai (bar sudah penuh).
signal selesai

## Masa kerja baiki, sama dengan masa bina dinding/perabot.
const MASA: float = 0.9
## Ketukan bunyi kerja diulang setiap jarak ini selagi membaiki.
const JARAK_BUNYI_KERJA: float = 0.26
const ISIPADU_BUNYI_KERJA: float = -7.0
const ISIPADU_BUNYI_SIAP: float = -3.0

const LEBAR: float = 16.0
const TINGGI: float = 3.0

var kemajuan: float = 0.0
var _masa_bunyi: float = 0.0

func _ready() -> void:
	z_index = 55
	# Kerja baiki berjalan: pemain berhenti sampai bar penuh (lihat
	# AstroAntaramuka.gerak_disekat).
	add_to_group(&"AksiSekatGerak")
	# Ketukan pertama terus kedengaran sebaik bar muncul.
	_bunyi("baiki", ISIPADU_BUNYI_KERJA)

func _process(delta: float) -> void:
	kemajuan = clampf(kemajuan + delta / MASA, 0.0, 1.0)
	_masa_bunyi -= delta
	if _masa_bunyi <= 0.0 and kemajuan < 1.0:
		_masa_bunyi = JARAK_BUNYI_KERJA
		_bunyi("baiki", ISIPADU_BUNYI_KERJA)
	queue_redraw()
	if kemajuan >= 1.0:
		set_process(false)
		_bunyi("baiki_siap", ISIPADU_BUNYI_SIAP)
		remove_from_group(&"AksiSekatGerak")
		selesai.emit()
		queue_free()

func _draw() -> void:
	var asas := Rect2(Vector2(-LEBAR * 0.5, 0.0), Vector2(LEBAR, TINGGI))
	draw_rect(asas, Color(0.05, 0.08, 0.15, 0.85))
	var isi := Rect2(asas.position, Vector2(LEBAR * clampf(kemajuan, 0.0, 1.0), TINGGI))
	draw_rect(isi, Color(0.5, 0.82, 1.0, 0.95))

# Sfx diambil melalui /root (bukan nama autoload) supaya ujian headless yang
# berjalan tanpa autoload tidak gagal, sama macam RancanganPerabot.
func _bunyi(nama: String, isipadu_db: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di(nama, global_position, isipadu_db)
