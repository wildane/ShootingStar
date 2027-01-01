extends CharacterBody2D

## Proksi pemain server ber-HP. Bentuk dan kumpulan sama seperti pemain
## singleplayer supaya mob boleh menyerangnya dengan logik yang sama.
## Kedudukan dan HP rasmi datang dari server_sesi/server_dunia; kerosakan
## dihantar kepada server untuk diproses sebagai vital "kerosakan".

class ProksiHP:
	extends Node
	signal kerosakan(jumlah: float)
	var hp: int = 10
	var max_hp: int = 10
	var is_dead: bool = false

	func take_damage(amount: float, _dari_mob: bool = false) -> void:
		if is_dead:
			return
		kerosakan.emit(amount)

signal kerosakan(jumlah: float)

## Saiz collider siluet kepala cut-out (kepala 87 lalai), sama dengan
## CollisionShape2D pemain dalam scene/astro/astro2.tscn.
const JEJARI_KEPALA: float = 4.0735
const TINGGI_KEPALA: float = 9.2332

var _hc: ProksiHP = null
## ID lapisan kawasan klien (0 = luar, 1 = dalam TheAquaHusk), diselaraskan
## oleh server_dunia setiap bingkai untuk sasaran mob dan lendir.
var id_lapisan_kawasan: int = 0
## Faktor kelajuan pemain MP yang dikira server: 1.0 penuh; 0.5 tanpa
## Basic EVA Jetpack atau durability 0 semasa di angkasa.
var faktor_kelajuan: float = 1.0

func pakai_kelajuan(faktor: float) -> void:
	faktor_kelajuan = clampf(faktor, 0.0, 1.0)

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("Player")
	add_to_group("PemainServer")
	var bentuk := CapsuleShape2D.new()
	bentuk.radius = JEJARI_KEPALA
	bentuk.height = TINGGI_KEPALA
	var kolider := CollisionShape2D.new()
	kolider.name = "CollisionShape2D"
	kolider.shape = bentuk
	add_child(kolider)
	_hc = ProksiHP.new()
	_hc.name = "HealthComponent"
	_hc.kerosakan.connect(_on_health_kerosakan)
	add_child(_hc)

func _on_health_kerosakan(jumlah: float) -> void:
	kerosakan.emit(jumlah)

## Mob yang memanggil terus badannya (lendir Husk Lurker).
func take_damage(amount: float, dari_mob: bool = true) -> void:
	if _hc != null:
		_hc.take_damage(amount, dari_mob)

## Selaraskan HP/is_dead dengan vital rasmi server.
func pakai_hp(hp: int, max_hp: int, mati: bool) -> void:
	if _hc == null:
		return
	_hc.max_hp = maxi(max_hp, 1)
	_hc.hp = clampi(hp, 0, _hc.max_hp)
	_hc.is_dead = mati or _hc.hp <= 0
