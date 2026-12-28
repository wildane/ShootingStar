@tool
extends Node2D

## Panduan editor sahaja untuk kawasan TheAquaHusk. Melukis dua segi empat
## berwarna di atas peta dalam editor Godot:
## - hijau: kawasan penuh (KawasanPenuh, menentukan topeng penutup luar)
## - ungu/merah jambu: kawasan gelap/trigger (KawasanGelap, aktif bila pemain
##   tempatan masuk)
## Nod ini tidak melukis apa-apa semasa permainan (Engine.is_editor_hint()).
## Gerak/ubah saiz nod Area2D KawasanPenuh dan KawasanGelap; panduan ini
## mengikut secara automatik.

const WARNA_PENUH_ISI := Color(0.25, 0.85, 0.45, 0.10)
const WARNA_PENUH_GARIS := Color(0.25, 0.85, 0.45, 0.90)
const WARNA_GELAP_ISI := Color(0.80, 0.35, 0.95, 0.14)
const WARNA_GELAP_GARIS := Color(1.0, 0.45, 0.60, 0.95)
const WARNA_LABEL := Color(1.0, 1.0, 1.0, 0.92)

@export var kawasan_penuh: NodePath = ^"../KawasanPenuh"
@export var kawasan_gelap: NodePath = ^"../KawasanGelap"

var _kotak_penuh: Rect2 = Rect2()
var _kotak_gelap: Rect2 = Rect2()


func _ready() -> void:
	if not Engine.is_editor_hint():
		set_process(false)
		return
	_kemas_kotak(true)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	_kemas_kotak()


func _kemas_kotak(paksa: bool = false) -> void:
	var penuh: Rect2 = _rect_dari_area(get_node_or_null(kawasan_penuh))
	var gelap: Rect2 = _rect_dari_area(get_node_or_null(kawasan_gelap))
	if paksa or penuh != _kotak_penuh or gelap != _kotak_gelap:
		_kotak_penuh = penuh
		_kotak_gelap = gelap
		queue_redraw()


func _rect_dari_area(area: Node) -> Rect2:
	if area == null or not (area is Area2D) or not area.is_inside_tree():
		return Rect2()
	var bentuk: CollisionShape2D = null
	for anak in area.get_children():
		if anak is CollisionShape2D:
			bentuk = anak as CollisionShape2D
			break
	if bentuk == null or not (bentuk.shape is RectangleShape2D):
		return Rect2()
	var segi := bentuk.shape as RectangleShape2D
	if segi.size.x <= 0.0 or segi.size.y <= 0.0:
		return Rect2()
	var xf: Transform2D = global_transform.affine_inverse() * bentuk.global_transform
	var separuh: Vector2 = segi.size * 0.5
	var kiri_atas := Vector2(INF, INF)
	var kanan_bawah := Vector2(-INF, -INF)
	for titik in [Vector2(-separuh.x, -separuh.y), Vector2(separuh.x, -separuh.y),
			separuh, Vector2(-separuh.x, separuh.y)]:
		var lokal: Vector2 = xf * titik
		kiri_atas.x = minf(kiri_atas.x, lokal.x)
		kiri_atas.y = minf(kiri_atas.y, lokal.y)
		kanan_bawah.x = maxf(kanan_bawah.x, lokal.x)
		kanan_bawah.y = maxf(kanan_bawah.y, lokal.y)
	return Rect2(kiri_atas, kanan_bawah - kiri_atas)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	if _kotak_penuh.size.x > 0.0 and _kotak_penuh.size.y > 0.0:
		draw_rect(_kotak_penuh, WARNA_PENUH_ISI, true)
		draw_rect(_kotak_penuh, WARNA_PENUH_GARIS, false, 2.0)
		draw_string(ThemeDB.fallback_font, _kotak_penuh.position + Vector2(8.0, 24.0),
			"Kawasan penuh", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, WARNA_LABEL)
	if _kotak_gelap.size.x > 0.0 and _kotak_gelap.size.y > 0.0:
		draw_rect(_kotak_gelap, WARNA_GELAP_ISI, true)
		draw_rect(_kotak_gelap, WARNA_GELAP_GARIS, false, 2.0)
		draw_string(ThemeDB.fallback_font, _kotak_gelap.position + Vector2(8.0, 48.0),
			"Kawasan gelap / trigger", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, WARNA_LABEL)
