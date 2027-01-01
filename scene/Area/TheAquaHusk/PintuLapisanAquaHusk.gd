extends Area2D

## Pintu keluar bawah tengah TheAquaHusk: jalan keluar dari lantai bawah.
## Trigger berada di celah bukaan pintu bawah (tengah x~267, celah dinding
## x~230..304), bukan di atas kaki dinding/bumbung. Pemain ID 1 yang
## berjalan keluar (gerak ke bawah) kembali ke ID 0. Pemain ID 0 dari luar
## tidak boleh masuk ikut pintu bawah (pintu ini keluar sahaja); jalan masuk
## ialah tangga bumbung. Pemain yang melintas di atas bumbung di luar celah
## pintu kekal ID 0. Collision layer dinding dalam player dikemas kini ikut ID.

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const PemainTempatanRef := preload("res://scene/astro/PemainTempatan.gd")

@export var id_luar: int = 0
@export var id_dalam: int = 1

const KUNCI_ULANG: float = 0.35

var _kunci: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	input_pickable = false
	add_to_group("PintuBawahAqua")


func dalam_jidar(pos_dunia: Vector2) -> bool:
	var bentuk := get_node_or_null("Bentuk") as CollisionShape2D
	if bentuk == null or not (bentuk.shape is RectangleShape2D):
		return false
	var size: Vector2 = (bentuk.shape as RectangleShape2D).size * 0.5
	var lokal: Vector2 = to_local(pos_dunia) - bentuk.position
	return Rect2(-size, size * 2.0).has_point(lokal)


func _pemain_tempatan() -> Node2D:
	return PemainTempatanRef.cari(get_tree()) as Node2D


func _process(delta: float) -> void:
	if _kunci > 0.0:
		_kunci = maxf(_kunci - delta, 0.0)
	if _kunci > 0.0 or not is_inside_tree():
		return
	var pemain := _pemain_tempatan()
	if pemain == null or not is_instance_valid(pemain):
		return
	if bool(pemain.get_meta("sedang_transisi", false)):
		return
	if not dalam_jidar(pemain.global_position):
		return
	var id: int = LapisanRef.id_pemain(pemain)
	var halaju := Vector2.ZERO
	if pemain is CharacterBody2D:
		halaju = (pemain as CharacterBody2D).velocity
	var aksi := ""
	# Pintu bawah keluar sahaja: ID 0 dari luar tidak boleh masuk ikut sini.
	if id == id_dalam and halaju.y > 1.0:
		aksi = "keluar_bawah"
	if aksi == "":
		return
	if NetworkManager.aktif and not NetworkManager.mod_server:
		_kunci = 0.5
		NetworkManager.send({"type": "lapisan_kawasan", "aksi": aksi})
		return
	_kunci = KUNCI_ULANG
	LapisanRef.tetapkan_id(pemain, id_luar)
