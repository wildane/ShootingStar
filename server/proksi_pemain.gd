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

	func take_damage(amount: float) -> void:
		if is_dead:
			return
		kerosakan.emit(amount)

signal kerosakan(jumlah: float)

var _hc: ProksiHP = null

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("Player")
	add_to_group("PemainServer")
	var bentuk := CapsuleShape2D.new()
	bentuk.radius = 6.0
	bentuk.height = 18.0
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
func take_damage(amount: float) -> void:
	if _hc != null:
		_hc.take_damage(amount)

## Selaraskan HP/is_dead dengan vital rasmi server.
func pakai_hp(hp: int, max_hp: int, mati: bool) -> void:
	if _hc == null:
		return
	_hc.max_hp = maxi(max_hp, 1)
	_hc.hp = clampi(hp, 0, _hc.max_hp)
	_hc.is_dead = mati or _hc.hp <= 0
