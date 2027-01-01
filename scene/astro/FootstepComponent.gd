extends Node

## Bunyi langkah pemain tempatan untuk SP dan MP. Dipasang hanya pada pemain
## tempatan oleh astro2.gd. Bunyi tidak pernah disiarkan kepada klien lain.
## Besi = lantai besi yang dibina di base (BuildGrid); selain itu pasir
## (asteroid, pulau semut dan tanah lain).

const KetukanDuniaRef := preload("res://scene/ui/KetukanDunia.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

const JENIS_BESI: String = "besi"
const JENIS_PASIR: String = "pasir"
const KELAJUAN_MIN_BERGERAK: float = 1.0
const NISBAH_MIN: float = 0.6
const NISBAH_MAKS: float = 1.6

var _grid_cache: Node = null

func _ready() -> void:
	# Kekal berjalan semasa tree dipause supaya bunyi langkah berhenti serta-merta
	# bila menu pause dibuka.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	Sfx.henti_langkah()

func _process(_delta: float) -> void:
	var pemain := get_parent() as CharacterBody2D
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		Sfx.henti_langkah()
		return
	if not bool(pemain.get_meta("local", true)):
		Sfx.henti_langkah()
		return
	if _perlu_henti(pemain):
		Sfx.henti_langkah()
		return
	var kelajuan: float = pemain.velocity.length()
	if kelajuan <= KELAJUAN_MIN_BERGERAK:
		Sfx.henti_langkah()
		return
	var max_speed: float = _max_speed_base(pemain)
	if max_speed <= 0.01:
		Sfx.henti_langkah()
		return
	var nisbah: float = clampf(kelajuan / max_speed, NISBAH_MIN, NISBAH_MAKS)
	var jenis: String = JENIS_BESI if (_atas_lantai_besi(pemain) or _atas_bumbung_aqua(pemain)) else JENIS_PASIR
	Sfx.mula_langkah(jenis, nisbah)

func _perlu_henti(pemain: Node) -> bool:
	var pokok := pemain.get_tree()
	if pokok == null or pokok.paused:
		return true
	if KetukanDuniaRef.ada_ui_terbuka(pemain):
		return true
	if not _di_base(pemain):
		return true
	if pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false)):
		return true
	var hc := pemain.get_node_or_null("HealthComponent")
	if hc != null and bool(hc.get("is_dead")):
		return true
	return false

func _di_base(pemain: Node) -> bool:
	var sm := pemain.get_node_or_null("StateMachine")
	if sm == null:
		return true
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return true
	return str(semasa.name).to_lower().contains("base")

func _max_speed_base(pemain: Node) -> float:
	var base := pemain.get_node_or_null("StateMachine/BaseState")
	if base == null:
		return 50.0
	var nilai = base.get("max_speed")
	if typeof(nilai) != TYPE_FLOAT and typeof(nilai) != TYPE_INT:
		return 50.0
	return float(nilai)

## Atas bumbung TheAquaHusk (pemain ID 0 dalam kawasan bumbung) main bunyi
## tapak kaki metal macam lantai besi base. Asteroid/Ant Island kekal pasir.
func _atas_bumbung_aqua(pemain: Node2D) -> bool:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return false
	if LapisanRef.id_pemain(pemain) != LapisanRef.ID_LUAR:
		return false
	for nod in pemain.get_tree().get_nodes_in_group("KegelapanAquaHusk"):
		if nod != null and is_instance_valid(nod) and nod.has_method("di_atas_bumbung"):
			if bool(nod.call("di_atas_bumbung", pemain.global_position)):
				return true
	return false

func _atas_lantai_besi(pemain: Node2D) -> bool:
	var grid := _dapat_build_grid(pemain)
	if grid == null:
		return false
	if grid.has_method("ada_lantai_besi"):
		return bool(grid.call("ada_lantai_besi", pemain.global_position))
	return false

func _dapat_build_grid(pemain: Node) -> Node:
	if is_instance_valid(_grid_cache) and _grid_cache.is_inside_tree():
		return _grid_cache
	_grid_cache = null
	var n: Node = pemain.get_parent()
	while n != null:
		var g := n.get_node_or_null("BuildGrid")
		if g != null and g.has_method("ada_lantai_besi"):
			_grid_cache = g
			return g
		n = n.get_parent()
	if pemain.is_inside_tree():
		var pokok := pemain.get_tree()
		if pokok != null:
			var g2: Node = pokok.get_first_node_in_group("BuildGrid")
			if g2 == null:
				g2 = pokok.root.find_child("BuildGrid", true, false)
			if g2 != null and g2.has_method("ada_lantai_besi"):
				_grid_cache = g2
				return g2
	return null
