extends Area2D

const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

@export var speed: float = 600.0  
@export var damage: float = 10.0  

# Jarak maksimum (ikut detection_range drone). Peluru hilang bila sampai,
# kena atau tak kena sasaran.
@export var max_range: float = 150.0

var is_direction_set: bool = false
var movement_direction: Vector2 = Vector2.RIGHT
var titik_mula: Vector2 = Vector2.ZERO

func _ready():
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_body_entered)
	top_level = true
	# Peluru pemain dalam TheAquaHusk (ID 1) terhenti pada dinding dalam
	# (layer kawasan 32). Peluru pemain bumbung (ID 0) tidak berinteraksi
	# dengan dinding dalam; kerosakan ikut semakan ID lapisan di bawah.
	var penembak: Variant = null
	if has_meta("pemain_penembak"):
		penembak = get_meta("pemain_penembak")
	if penembak == null:
		penembak = SuluhanRef.pemain_tempatan_dari(self)
	if penembak != null and LapisanRef.id_pemain(penembak as Node) == LapisanRef.ID_AQUA:
		collision_mask |= LapisanRef.bit_untuk_id(LapisanRef.ID_AQUA)
	# Lapisan kawasan peluru: utamakan meta id_lapisan_kawasan (server/MP),
	# kemudian lapisan penembak sebenar. Didaftar untuk resolver z berpusat.
	var lap_peluru: int = LapisanRef.ID_LUAR
	if has_meta(LapisanRef.META_ID_LAPISAN):
		lap_peluru = maxi(0, int(get_meta(LapisanRef.META_ID_LAPISAN)))
	elif penembak != null and is_instance_valid(penembak) and penembak is Node:
		lap_peluru = LapisanRef.id_dari_nod(penembak as Node)
	set_meta(LapisanRef.META_ID_LAPISAN, lap_peluru)
	LapisanRef.daftar_entiti_z(self)
	LapisanRef.z_asal_entiti(self)
	
	var visual = get_node_or_null("Sprite2D")
	if visual: visual.position = Vector2.ZERO
		
	var collision = get_node_or_null("CollisionShape2D")
	if collision: collision.position = Vector2.ZERO
	
	get_tree().create_timer(3.0).timeout.connect(queue_free)

func _physics_process(delta):
	if not is_direction_set:
		movement_direction = Vector2.RIGHT.rotated(global_rotation)
		# Simpan titik mula pada frame pertama (posisi sudah ditetapkan oleh drone)
		titik_mula = global_position
		is_direction_set = true

	global_position += movement_direction * speed * delta

	# Sampai had jarak drone: hilang, tak kira kena atau tidak
	if global_position.distance_to(titik_mula) >= max_range:
		queue_free()

func _on_body_entered(object):
	var actual_enemy = object
	if object is Area2D and object.get_parent():
		actual_enemy = object.get_parent()
		
	# Multiplayer: server mob (cermin) tidak menerima damage tempatan; damage
	# sudah dipohon melalui drone_shot. Peluru hilang bila kena.
	if actual_enemy.get_meta("dari_server", false):
		queue_free()
		return

	if actual_enemy.is_in_group("enemy"):
		# Peluru hanya mencederakan sasaran dengan ID lapisan kawasan yang sama.
		# Peluru pemain bumbung (ID 0) tidak menembus bumbung ke mob dalam (ID 1).
		var pemain_tembak: Variant = null
		if has_meta("pemain_penembak"):
			pemain_tembak = get_meta("pemain_penembak")
		if pemain_tembak == null or not is_instance_valid(pemain_tembak):
			pemain_tembak = SuluhanRef.pemain_tempatan_dari(self)
		if pemain_tembak != null and not LapisanRef.sama_lapisan(pemain_tembak, actual_enemy):
			return
		# Dalam kawasan gelap TheAquaHusk, mob hanya boleh kena bila berada
		# dalam suluhan Flashlight. Jika tidak, peluru miss (tiada kerosakan).
		if pemain_tembak != null and pemain_tembak is Node2D:
			var tangan_gun: String = str(get_meta("tangan_gun", ""))
			if not SuluhanRef.tembakan_boleh_mengenai(pemain_tembak as Node2D, actual_enemy as Node2D, tangan_gun):
				return
		# Mencarikan komponen nyawa yang telah diasingkan
		var sumber_hp: Node = actual_enemy
		if actual_enemy.has_node("HealthComponent"):
			var hc = actual_enemy.get_node("HealthComponent")
			hc.take_damage(damage)
			sumber_hp = hc
		elif actual_enemy.has_method("take_damage"):
			actual_enemy.take_damage(damage)

		# Nombor damage terapung + paparan HP (cth: 3/4) di atas musuh
		DamageNumber.tunjuk(actual_enemy, actual_enemy.global_position, damage)

		var hp_sekarang: int = -1
		var hp_maks: int = -1
		if "hp" in sumber_hp and "max_hp" in sumber_hp:
			hp_sekarang = int(sumber_hp.hp)
			hp_maks = int(sumber_hp.max_hp)
		elif "hp" in actual_enemy and "max_hp" in actual_enemy:
			hp_sekarang = int(actual_enemy.hp)
			hp_maks = int(actual_enemy.max_hp)
		if hp_maks > 0:
			DamageNumber.tunjuk_hp(actual_enemy, hp_sekarang, hp_maks)
		var sm_skill = get_node_or_null("/root/SkillManager")
		if sm_skill != null:
			var dari_dron: bool = bool(get_meta("dari_drone", false))
			var dari_pemain: bool = bool(get_meta("dari_pemain", false))
			var mati: bool = hp_sekarang >= 0 and hp_sekarang <= 0
			if dari_dron:
				sm_skill.call("tambah_aksi", "drone_hit", 1)
				if mati:
					sm_skill.call("tambah_aksi", "drone_kill", 1)
			elif dari_pemain:
				sm_skill.call("tambah_aksi", "firearm_hit", 1)
				var pos_p: Variant = get_meta("pos_pemain", null)
				if typeof(pos_p) == TYPE_VECTOR2 and (pos_p as Vector2).distance_to(actual_enemy.global_position) >= 100.0:
					sm_skill.call("tambah_aksi", "marksman_hit", 1)
			if (dari_dron or dari_pemain) and mati and not actual_enemy.has_meta("skill_bunuh"):
				actual_enemy.set_meta("skill_bunuh", true)
				sm_skill.call("tambah_aksi", "mob_kill", 1)
		print("Peluru tepat mengenai musuh: ", actual_enemy.name)
		queue_free()
		return

	# Dinding, pintu atau asteroid (layer wall / environment): peluru terhenti
	# dan hilang, tak tembus struktur yang dibina pemain.
	if object is StaticBody2D or actual_enemy is StaticBody2D:
		queue_free()
