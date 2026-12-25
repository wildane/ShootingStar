extends Node

## Bunyi jetpack terbang pemain tempatan untuk SP dan MP. Dipasang hanya pada
## pemain tempatan oleh astro2.gd. Bunyi tidak pernah disiarkan kepada klien
## lain. Logik fly dan logik jetpack sedia ada tidak diubah; komponen ini
## hanya membaca keadaan semasa.
## Gelung penuh dimainkan HANYA bila:
##  (a) pemain di AngkasaState dan jetpack aktif (JetThruster menyala), dan
##  (b) slot backpack pemain ada jetpack (apa-apa jenis/upgrade).
## Berhenti bila berhenti terbang, masuk base, jetpack ditanggal, mati,
## atau keluar permainan.

const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

func _ready() -> void:
	# Kekal berjalan semasa tree dipause supaya bunyi berhenti serta-merta
	# bila menu pause dibuka.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	Sfx.henti_jetpack_fly(self)

func _process(_delta: float) -> void:
	var pemain := get_parent() as CharacterBody2D
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		Sfx.henti_jetpack_fly(self)
		return
	if not bool(pemain.get_meta("local", true)):
		Sfx.henti_jetpack_fly(self)
		return
	if not _perlu_terbang(pemain):
		Sfx.henti_jetpack_fly(self)
		return
	Sfx.mula_jetpack_fly(self)

func _perlu_terbang(pemain: Node) -> bool:
	var pokok := pemain.get_tree()
	if pokok == null or pokok.paused:
		return false
	if not _di_angkasa(pemain):
		return false
	if not _ada_jetpack(pemain):
		return false
	if pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false)):
		return false
	var hc := pemain.get_node_or_null("HealthComponent")
	if hc != null and bool(hc.get("is_dead")):
		return false
	return _jet_aktif(pemain)

func _di_angkasa(pemain: Node) -> bool:
	var sm := pemain.get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return false
	return str(semasa.name).to_lower().contains("angkasa")

func _ada_jetpack(pemain: Node) -> bool:
	# Mana-mana item dalam slot backpack dikira jetpack (Aurora atau set lain,
	# apa-apa nilai upgrade). Semakan guna sumber visual/meta yang sama seperti
	# EquipAurora dan visual jetpack.
	return EquipAuroraRef.item_slot(pemain, "backpack") != ""

func _jet_aktif(pemain: Node) -> bool:
	var jet := pemain.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
	if jet != null:
		return jet.emitting
	var angkasa := pemain.get_node_or_null("SpriteAngkasa")
	if angkasa != null:
		var gerak = angkasa.get("_gerak_aktif")
		if gerak != null:
			return bool(gerak)
	return false
