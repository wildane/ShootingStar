extends Node2D

const DurabilityRef := preload("res://scene/Item/Durability.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

@export var rotation_speed: float = 3.0    # Kelajuan dron pusing keliling player
@export var orbit_radius: float = 20.0     # Jarak rapat dron dengan Player
@export var detection_range: float = 150.0  # Julat jarak untuk serang musuh
@export var bullet_scene: PackedScene      # Fail Bullet.tscn di Inspector

# === 🔥 EXPORT COOLDOWN TIMER (Boleh ubah terus dari Inspector) ===
@export_group("Weapon Settings")
@export var shoot_cooldown: float = 2.0    # Set 2.0 untuk 2 saat, 0.5 untuk setengah saat
@export var kos_tenaga_tembakan: float = 6.0  # tenaga player dipakai setiap tembakan

# === PERGERAKAN KE SASARAN ===
@export_group("Pergerakan Sasaran")
@export var kelajuan_kejar_sasaran: float = 5.0  # rad/s slide keliling player ke arah musuh
@export var kelajuan_pusing_arahan: float = 10.0  # rad/s untuk pusing muncung

# === LAYER CONFIGURATION ====
@export_group("Collision Layers Setup")
# Layer dinding/pintu (2) DAN persekitaran/meteorit (8). Meteorit mesti
# menghalang garis pandangan, kalau tidak dron menembak musuh di belakangnya
# dan peluru hanya pecah pada meteorit itu.
@export_flags_2d_physics var layers_that_block: int = 2 | 8
@export_flags_2d_physics var layers_for_enemies: int = 1 

var target_player: CharacterBody2D = null
var current_enemy: Node2D = null
var angle: float = 0.0

# Pembolehubah dalaman untuk mengira masa bertenang
var cooldown_timer: float = 0.0

@onready var sprite = $Sprite2D 

func _ready():
	add_to_group("Drone")
	if target_player == null:
		target_player = get_tree().get_first_node_in_group("Player")
	# Z dron ikut lapisan pemain sasaran (ID 0 atas bumbung -> z > 50).
	LapisanRef.daftar_entiti_z(self)
	LapisanRef.atur_z_pada_posisi(self)

func _physics_process(delta):
	if not is_instance_valid(target_player):
		var p_nodes = get_tree().get_nodes_in_group("Player")
		if not p_nodes.is_empty():
			target_player = p_nodes[0]
		return

	# Jika player mati, drone hilang dan berhenti berfungsi sehingga respawn
	if target_player.has_node("HealthComponent"):
		var hc = target_player.get_node("HealthComponent")
		if hc.get("is_dead"):
			visible = false
			return
	visible = true
		
	# 1. SET KEDUDUKAN ORBIT (Mengelilingi Player)
	# Tiada musuh: pusing keliling player macam biasa.
	# Ada musuh: slide ke titik orbit PALING DEKAT dengan musuh (depan, kiri,
	# kanan atau belakang) dan berhenti di situ untuk menembak.
	var sudut_sasaran: float = angle
	if is_instance_valid(current_enemy):
		sudut_sasaran = (current_enemy.global_position - target_player.global_position).angle()
		angle = lerp_angle(angle, sudut_sasaran, clampf(kelajuan_kejar_sasaran * delta, 0.0, 1.0))
	else:
		angle += rotation_speed * delta
	var offset = Vector2(cos(angle), sin(angle)) * orbit_radius
	global_position = target_player.global_position + offset

	# Arah larian orbit (tangen) = hadapan asal dron bila tiada sasaran
	var arah_lawan_jam: float = 1.0 if rotation_speed >= 0.0 else -1.0
	var arah_larian: float = angle + arah_lawan_jam * (PI * 0.5)

	# 2. URUS KIRAAN MASA COOLDOWN (Tolak masa setiap frame secara mutlak)
	if cooldown_timer > 0:
		cooldown_timer -= delta

	# 3. CARI MUSUH TERDEKAT
	_find_closest_enemy()

	# 4. KUNCI SASARAN & TEMBAK AUTOMATIK (Sekatan Cooldown Ketat)
	if is_instance_valid(current_enemy):
		# Mengadap musuh yang disasarkan
		var arah_musuh: float = (current_enemy.global_position - global_position).angle()
		_putar_ke(arah_musuh, delta)
		
		# Tembak serta-merta bila detect musuh, walaupun masih bergerak ke orbit
		# terdekat. Peluru dihalakan terus ke musuh dalam shoot_bullet().
		if not (has_meta("mp_remote") and get_meta("mp_remote")):
			if cooldown_timer <= 0:
				shoot_bullet()
				cooldown_timer = _cooldown_berkesan()
	else:
		# Tiada sasaran: muncung ikut arah larian orbit
		_putar_ke(arah_larian, delta)

func _find_closest_enemy():
	var all_enemies: Array = get_tree().get_nodes_in_group("enemy")
	all_enemies += get_tree().get_nodes_in_group("enemy_mp")
	var closest_enemy: Node2D = null
	var shortest_distance: float = detection_range

	for enemy in all_enemies:
		if is_instance_valid(enemy) and not enemy.get("is_dying"):
			# Mob NEUTRAL tidak ditembak automatik. Ia jadi sasaran selepas
			# pemain menekan ikon tembak (jenis bertukar AGGRESSIVE).
			if not JenisMob.boleh_tembak_auto(enemy):
				continue
			if not SuluhanRef.tembakan_boleh_mengenai(target_player, enemy):
				continue
			var distance = target_player.global_position.distance_to(enemy.global_position)
			if distance < shortest_distance:
				# Semak laluan lurus bebas dinding dari pusat Player
				if _is_line_of_sight_clear(enemy):
					shortest_distance = distance
					closest_enemy = enemy

	current_enemy = closest_enemy

# Pusing muncung ke sudut global dengan had kelajuan.
func _putar_ke(sudut_sasaran: float, delta: float) -> void:
	var berat: float = clampf(kelajuan_pusing_arahan * delta, 0.0, 1.0)
	global_rotation = lerp_angle(global_rotation, sudut_sasaran, berat)

func _is_line_of_sight_clear(enemy: Node2D) -> bool:
	var space_state = get_world_2d().direct_space_state
	var start_pos = target_player.global_position
	var query = PhysicsRayQueryParameters2D.create(start_pos, enemy.global_position)
	
	var exclude_list: Array[RID] = []
	if is_instance_valid(target_player):
		exclude_list.append(target_player.get_rid())
		
	if enemy.has_node("DetectionArea"):
		var enemy_area = enemy.get_node("DetectionArea")
		if enemy_area is Area2D:
			exclude_list.append(enemy_area.get_rid())
			
	query.exclude = exclude_list
	# Wajib periksa badan penghalang: dinding, pintu dan meteorit/asteroid.
	query.collision_mask = layers_that_block | layers_for_enemies
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var result = space_state.intersect_ray(query)
	
	if result:
		var collider = result.collider
		if collider == enemy or (collider.get_parent() && collider.get_parent() == enemy):
			return true
		else:
			return false # Terhalang dinding
			
	return true

## Boleh tembak mob ini sekarang? Dipakai oleh ikon tembak.
## Dron yang tidak aktif (tiada dalam scene atau tersembunyi) tidak boleh,
## dan mob di belakang dinding atau meteorit tidak boleh (ray dron sendiri).
func boleh_sasar(mob: Node2D) -> bool:
	if not is_inside_tree() or not is_visible_in_tree() or is_queued_for_deletion():
		return false
	if bullet_scene == null:
		return false
	if not is_instance_valid(target_player) or not SasaranPemain.hidup(target_player):
		return false
	if mob == null or not is_instance_valid(mob):
		return false
	if target_player.global_position.distance_to(mob.global_position) > detection_range:
		return false
	if not SuluhanRef.tembakan_boleh_mengenai(target_player, mob):
		return false
	# Ray dron sendiri: dinding, pintu dan meteorit menyekat pandangan.
	return _is_line_of_sight_clear(mob)

## Lepaskan SATU tembakan ke arah mob ini (dipanggil ikon tembak).
## Mob TIDAK ditukar jadi aggressive di sini. Ia jadi aggressive hanya bila
## peluru betul-betul kena dan HealthComponent mob itu menerima kerosakan.
func tembak_ke(mob: Node2D) -> bool:
	if cooldown_timer > 0.0:
		return false
	if not boleh_sasar(mob):
		return false
	if not _lepas_peluru(mob):
		return false
	cooldown_timer = _cooldown_berkesan()
	return true

func shoot_bullet() -> void:
	_lepas_peluru(current_enemy)

## Keluarkan satu peluru ke arah sasaran (atau ikut hala muncung kalau tiada
## sasaran). Pulang true kalau peluru benar-benar keluar.
func _lepas_peluru(sasaran: Node2D) -> bool:
	if bullet_scene == null:
		return false
	if is_instance_valid(sasaran) and is_instance_valid(target_player):
		if not SuluhanRef.tembakan_boleh_mengenai(target_player, sasaran):
			return false
	# Tembakan memakai tenaga player
	if is_instance_valid(target_player):
		var tenaga = target_player.get_node_or_null("EnergyComponent")
		if tenaga and not tenaga.guna_tembakan(kos_tenaga_tembakan):
			return false
		var data_dron: Dictionary = DurabilityRef.data_alat(target_player, "drone")
		if data_dron.is_empty() or DurabilityRef.nilai(data_dron) <= 0:
			return false

	var net = get_node_or_null("/root/NetworkManager")
	var ke_server := false
	var id_musuh := 0
	if net != null and bool(net.get("aktif")) and is_instance_valid(sasaran) and sasaran.get_meta("dari_server", false):
		id_musuh = int(sasaran.get_meta("id_server", 0))
		ke_server = id_musuh > 0
	if ke_server:
		# Multiplayer: server simulasikan peluru dan siarkan visual + kesan
		# hit kepada semua klien pada masa yang sama.
		net.call("send", {
			"type": "drone_shot",
			"id": id_musuh,
			"dx": global_position.x,
			"dy": global_position.y,
			"cooldown": shoot_cooldown,
			"range": detection_range,
		})
	else:
		var bullet = bullet_scene.instantiate()
		# Meta penembak mesti wujud sebelum add_child supaya _ready peluru
		# mengambil lapisan kawasan penembak dengan betul.
		bullet.set_meta("dari_drone", true)
		bullet.set_meta("pemain_penembak", target_player)
		if bullet is Node and target_player != null and is_instance_valid(target_player):
			(bullet as Node).set_meta("id_lapisan_kawasan", LapisanRef.id_dari_nod(target_player))
		get_tree().current_scene.add_child(bullet)
		var sm_skill = get_node_or_null("/root/SkillManager")
		if sm_skill != null and "damage" in bullet:
			bullet.damage = float(bullet.damage) * float(sm_skill.call("darab", "drone_damage"))
		bullet.global_position = global_position
		# Hala peluru terus ke musuh supaya tembakan tepat walaupun dron
		# masih berpusing/bergerak ke posisi orbit terdekat.
		if is_instance_valid(sasaran):
			bullet.global_rotation = (sasaran.global_position - global_position).angle()
		else:
			bullet.global_rotation = global_rotation
		# Peluru ikut julat drone ini: hilang bila sampai detection_range
		if "max_range" in bullet:
			bullet.max_range = detection_range
	Sfx.mainkan_di("tembakan", global_position, -7.0)
	_shake_drone_sprite()
	# MP: server kurangkan sekali melalui drone_shot; klien tunggu snapshot.
	if not ke_server and is_instance_valid(target_player):
		var baru: int = DurabilityRef.kurangkan_alat(target_player, "drone", 1)
		if baru <= 0:
			for dep in get_tree().get_nodes_in_group("DroneDeployer"):
				if is_instance_valid(dep) and dep.has_method("_matikan_drone"):
					dep.call_deferred("_matikan_drone")
					break
	return true

func _shake_drone_sprite():
	if sprite:
		var shake_tween = create_tween()
		var shake_strength: float = 4.0 
		var rand_pos1 = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
		var rand_pos2 = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
		
		shake_tween.tween_property(sprite, "position", rand_pos1, 0.03)
		shake_tween.tween_property(sprite, "position", rand_pos2, 0.03)
		shake_tween.tween_property(sprite, "position", Vector2.ZERO, 0.03)


func _cooldown_berkesan() -> float:
	var sm_skill = get_node_or_null("/root/SkillManager")
	if sm_skill != null:
		return shoot_cooldown / maxf(float(sm_skill.call("darab", "drone_fire_rate")), 0.2)
	return shoot_cooldown
