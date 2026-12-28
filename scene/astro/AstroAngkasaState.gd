extends AstroAntaramuka
class_name AstroAngkasaState

const DurabilityRef := preload("res://scene/Item/Durability.gd")
const MASA_JET_DURA: float = 18.0
var _masa_jet_dura: float = 0.0

## Gerak bila tekan tanah (click to move): DIMATIKAN. Tukar kepada true untuk
## hidupkan semula. Kawalan lain (joystick, WASD, ikon tembak, UI) tidak
## terjejas.
var boleh_gerak_klik: bool = false

# ==========================================================
# EXPORTS (BOLEH LARAS DI INSPECTOR ANGKASASTATE)
# ==========================================================
@export_group("Fizik Angkasa")
@export var max_speed: float = 50.0          
@export var acceleration: float = 12.0       
@export var rotation_speed: float = 8.0      
@export var sprite_direction_offset: float = 90.0 
@export var reverse_speed_multiplier: float = 0.5 # Potong kelajuan undur (0.5 = 50%)

@export_group("Tetapan Joystick")
@export var joystick_range: float = 60.0     
@export var deadzone: float = 0.1            

@export_group("Klik Untuk Gerak (Click To Move)")
@export var click_to_move: bool = true
@export var jarak_berhenti: float = 12.0
@export var jarak_perlahan: float = 80.0 # mula perlahan bila jarak kurang dari ini

# ==========================================================
# INTERNAL VARIABLES
# ==========================================================
var joystick_active: bool = false
var joystick_id: int = -1
var joystick_center: Vector2 = Vector2.ZERO
var joystick_dir: Vector2 = Vector2.ZERO
var velocity_target: Vector2 = Vector2.ZERO

# Klik/tap = terbang ke titik itu (dibatalkan bila joystick digerakkan)
var ada_target: bool = false
var pos_target: Vector2 = Vector2.ZERO

var touches: Dictionary = {}

var lock_on_comp: LockOnComponent = null

func masuk_state() -> void:
	_masa_jet_dura = 0.0
	print("-> Mengaktifkan Visual AngkasaState (Guna Sentuhan Tepat Komponen)")
	
	var sprite_angkasa = astro.get_node_or_null("SpriteAngkasa")
	if sprite_angkasa:
		sprite_angkasa.show()
	# Buang sisa zarah jet dari tempat lama sebelum pemain mula bergerak.
	set_jet_aktif(false)
		
	var sprite_base = astro.get_node_or_null("SpriteBase")
	if sprite_base:
		sprite_base.hide()
	
	joystick_active = false
	joystick_id = -1
	joystick_dir = Vector2.ZERO
	touches.clear()
	ada_target = false

	# Sambung semula jari yang masih menekan skrin dan sasaran click-to-move
	# dari state sebelumnya, supaya pergerakan tidak terhenti bila bertukar.
	var warisan := warisi_kawalan_sentuh(joystick_range, deadzone)
	touches = warisan["sentuhan"]
	joystick_active = warisan["ada"]
	joystick_id = warisan["id"]
	joystick_center = warisan["pusat"]
	joystick_dir = warisan["arah"]
	if warisan["sasaran_ada"] and joystick_dir.length() == 0.0 and astro:
		pos_target = warisan["sasaran_pos"]
		ada_target = astro.global_position.distance_to(pos_target) > jarak_berhenti
	
	if astro:
		lock_on_comp = astro.get_node_or_null("LockOnComponent")
		if lock_on_comp:
			lock_on_comp.setup(astro)

func keluar_state() -> void:
	var sprite_angkasa = astro.get_node_or_null("SpriteAngkasa")
	if sprite_angkasa:
		sprite_angkasa.hide()
		
	set_jet_aktif(false)
		
	if lock_on_comp:
		lock_on_comp.buka_lock()

func kendalikan_input(event: InputEvent) -> void:
	if not astro or not astro.get_meta("local", false):
		return

	if event is InputEventScreenTouch:
		# Sentuhan yang dibatalkan sistem (touchcancel pelayar) dikira lepas jari.
		if event.pressed and not event.canceled:
			# Setiap tekan jari baharu mula semula joystick. Web/Safari boleh
			# kehilangan event lepas, jadi joystick_id lama (indeks berbeza) tidak
			# boleh menahan jari baharu daripada mengawal gerakan.
			touches.clear()
			touches[event.index] = event.position
			
			if lock_on_comp:
				lock_on_comp.periksa_sentuhan(event.position)
			
			joystick_id = event.index
			joystick_active = true
			joystick_center = event.position
			joystick_dir = Vector2.ZERO
			
			# CLICK TO MOVE: tekan = terbang ke titik yang ditekan
			# (dimatikan semasa mod bina supaya klik digunakan untuk letak bangunan,
			# dan dimatikan terus oleh boleh_gerak_klik)
			if boleh_gerak_klik and click_to_move and not mod_bina_aktif():
				pos_target = _skrin_ke_dunia(event.position)
				ada_target = true
		else:
			touches.erase(event.index)
			if event.index == joystick_id:
				joystick_id = -1
				joystick_active = false
				joystick_dir = Vector2.ZERO

	if event is InputEventScreenDrag:
		# Abaikan drag untuk jari yang tiada rekod tekan (jari hantu selepas
		# menu dibuka/ditutup): joystick tidak boleh bergerak sendiri.
		if not touches.has(event.index):
			return
		touches[event.index] = event.position

		if event.index == joystick_id:
			var delta: Vector2 = event.position - joystick_center
			if delta.length() > joystick_range:
				delta = delta.limit_length(joystick_range)
			var normalized: Vector2 = delta / joystick_range
			if normalized.length() < deadzone:
				joystick_dir = Vector2.ZERO
			else:
				joystick_dir = normalized
				ada_target = false # joystick ambil alih kawalan

# Buang semua state sentuhan: dipanggil bila menu dibuka/ditutup atau bila
# cubitan zoom dua jari bermula, supaya joystick dan click-to-move berhenti.
func kosongkan_kawalan_sentuh() -> void:
	touches.clear()
	joystick_active = false
	joystick_id = -1
	joystick_center = Vector2.ZERO
	joystick_dir = Vector2.ZERO
	ada_target = false
	if astro:
		astro.velocity = Vector2.ZERO

func mod_bina_aktif() -> bool:
	return (is_instance_valid(BuildManager) and BuildManager.mod_pembinaan) or BuildGrid.mod_aktif

func _skrin_ke_dunia(pos_skrin: Vector2) -> Vector2:
	# Tukar posisi skrin (klik) kepada posisi dunia (ikut kamera)
	return astro.get_viewport().get_canvas_transform().affine_inverse() * pos_skrin

## Durability: jetpack -1 setiap 18 saat terbang (100 = 1800 s = 30 minit).
## Hanya pemain tempatan;
## SP dan MP guna logik yang sama. Space Helmet pula susut 2 setiap 60 s
## dipakai melalui StatusPemain (SP) / server_vital (MP).
var _masa_skill_jetpack: float = 0.0
var _jarak_skill: float = 0.0

func _kemas_kini_dura(delta: float) -> void:
	if astro == null or not is_instance_valid(astro) or not bool(astro.get_meta("local", false)):
		return
	var jet := astro.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
	var terbang: bool = jet != null and jet.emitting
	var sm_skill = get_node_or_null("/root/SkillManager")
	if sm_skill != null and terbang:
		_masa_skill_jetpack += delta
		if _masa_skill_jetpack >= 1.0:
			var detik_j: int = int(_masa_skill_jetpack)
			_masa_skill_jetpack -= float(detik_j)
			sm_skill.call("tambah_aksi", "jetpack", detik_j)
	var hasil: Dictionary = DurabilityRef.langkah_masa_jetpack(_masa_jet_dura, delta, terbang)
	_masa_jet_dura = float(hasil.get("masa", 0.0))
	var baki_susut: int = int(hasil.get("susut", 0))
	while baki_susut > 0:
		if EquipAuroraRef.item_slot(astro, "backpack") != "item_0042":
			break
		var ambil: int = mini(baki_susut, DurabilityRef.SUSUT_JETPACK_DIPAKAI)
		var sisa: int = DurabilityRef.kurangkan_aurora(astro, "backpack", ambil)
		baki_susut -= ambil
		if sisa <= 0:
			set_jet_aktif(false)
			break

## Faktor kelajuan jetpack di angkasa: 1.0 jika Basic EVA Jetpack dipakai
## dengan durability > 0, 0.5 jika tiada atau durability 0. BaseState tidak
## memanggil fungsi ini supaya kelajuan base kekal normal.
## Faktor penggunaan bahan api jetpack (tenaga gerak) ikut skill Jetpack.
func _faktor_jetpack_fuel() -> float:
	var sm := get_node_or_null("/root/SkillManager")
	if sm == null:
		return 1.0
	return float(sm.call("darab", "jetpack_fuel"))

func faktor_kelajuan_jetpack_pemain() -> float:
	if astro == null or not is_instance_valid(astro):
		return 1.0
	return DurabilityRef.faktor_kelajuan_jetpack(
		EquipAuroraRef.item_slot(astro, "backpack"),
		EquipAuroraRef.dura_slot(astro, "backpack"))

func kemas_kini_fizik(delta: float) -> void:
	_kemas_kini_dura(delta)
	if not astro or not astro.get_meta("local", false):
		if astro:
			astro.global_position = astro.global_position.lerp(astro.target_pos, 15.0 * delta)
		return

	# Aksi bina/roboh/baiki masih berjalan: player berhenti sepenuhnya.
	if gerak_disekat():
		joystick_dir = Vector2.ZERO
		joystick_active = false
		ada_target = false
		astro.velocity = Vector2.ZERO
		set_jet_aktif(false)
		return

	# Mod bina sedang aktif: player berhenti sepenuhnya (tak gerak / tak pusing)
	if mod_bina_aktif():
		ada_target = false
		joystick_dir = Vector2.ZERO
		astro.velocity = Vector2.ZERO
		set_jet_aktif(false)
		return

	var sprite_angkasa = astro.get_node_or_null("SpriteAngkasa")
	# Penalti berat: 90%..100% had = separuh kelajuan; >100% = tak bergerak.
	# Jetpack: tanpa Basic EVA Jetpack aktif di angkasa = separuh kelajuan.
	var faktor: float = faktor_kelajuan_pemain()
	var faktor_jetpack: float = faktor_kelajuan_jetpack_pemain()
	var sm_skill = get_node_or_null("/root/SkillManager")
	var faktor_skill: float = float(sm_skill.call("darab", "move_speed")) if sm_skill != null else 1.0
	var kelajuan_asas_berkesan: float = max_speed * faktor * faktor_jetpack * faktor_skill
	var current_max_speed = kelajuan_asas_berkesan

	# WASD papan kekunci + joystick sentuh (sentuhan diutamakan)
	var arah: Vector2 = arah_gabungan(joystick_dir)
	if arah != joystick_dir:
		ada_target = false # WASD batalkan click-to-move

	# CLICK TO MOVE: jika joystick tak disentuh, terbang ke titik yang diklik
	if boleh_gerak_klik and arah.length() == 0.0 and ada_target:
		var ke_target: Vector2 = pos_target - astro.global_position
		var jarak: float = ke_target.length()
		if jarak <= jarak_berhenti:
			ada_target = false # dah sampai
		else:
			arah = ke_target / jarak
			# Perlahan sedikit bila hampir sampai supaya tak terlebih laju (inersia)
			current_max_speed *= clampf(jarak / maxf(jarak_perlahan, 1.0), 0.25, 1.0)

	# 1. HADKAN PANJANG VEKTOR JOYSTICK (Maksimum 1.0 supaya penjuru tidak melimpah laju)
	var cuba_gerak_berat: bool = arah.length() > 0.01
	var input_terhad = arah.limit_length(1.0)
	if faktor <= 0.0:
		input_terhad = Vector2.ZERO

	# TENAGA: bergerak memakai tenaga, habis tenaga = tak boleh bergerak
	var komponen_tenaga = astro.get_node_or_null("EnergyComponent")
	if komponen_tenaga:
		if input_terhad.length() > 0.0:
			if komponen_tenaga.ada_tenaga():
				komponen_tenaga.guna_gerak(delta, _faktor_jetpack_fuel())
			else:
				input_terhad = Vector2.ZERO

	# Auto-aim Gun: badan hadap musuh. Kelajuan tidak dipotong semasa auto-aim
	# supaya pemain boleh lari/undur sambil menembak dengan speed sama.
	var arah_senjata = astro.get_meta("senjata_arah", Vector2.ZERO)
	var auto_aim: bool = typeof(arah_senjata) == TYPE_VECTOR2 \
			and (arah_senjata as Vector2).length() > 0.01

	# 2. LOGIK KELAJUAN UNDUR (REVERSE SPEED)
	if input_terhad.length() > 0 and not auto_aim:
		if lock_on_comp and lock_on_comp.is_locked and is_instance_valid(lock_on_comp.target_mob):
			# JIKA LOCK-ON AKTIF: Undur dikira menjauhi sasaran musuh
			var arah_ke_musuh = (lock_on_comp.target_mob.global_position - astro.global_position).normalized()
			
			# Dot product < -0.2 bermaksud joystick ditarik berlawanan arah dengan musuh (undur)
			if input_terhad.dot(arah_ke_musuh) < -0.2:
				current_max_speed = kelajuan_asas_berkesan * reverse_speed_multiplier
		else:
			# JIKA TIADA LOCK-ON: Undur dikira berdasarkan arah muncung sprite semasa
			if sprite_angkasa:
				var rad_offset = deg_to_rad(sprite_direction_offset)
				var arah_depan = Vector2.UP.rotated(sprite_angkasa.rotation - rad_offset)
				if input_terhad.dot(arah_depan) < -0.2:
					current_max_speed = kelajuan_asas_berkesan * reverse_speed_multiplier

	# 3. KIRA DAN JALANKAN PERGERAKAN FIZIK
	velocity_target = input_terhad * current_max_speed
	astro.velocity = astro.velocity.lerp(velocity_target, acceleration * delta)
	astro.move_and_slide()
	_lapor_cubaan_gerak_berat(cuba_gerak_berat)

	# --- LOGIK VISUAL & ROTASI ---
	var jet_thruster = astro.get_node_or_null("SpriteAngkasa/JetThruster")
	var collision = astro.get_node_or_null("CollisionShape2D")

	if input_terhad.length() > 0:
		if jet_thruster and not jet_thruster.emitting:
			set_jet_aktif(true)
	else:
		if jet_thruster and jet_thruster.emitting:
			set_jet_aktif(false)

	if sprite_angkasa and auto_aim:
		var final_target_angle: float = (arah_senjata as Vector2).angle() + deg_to_rad(sprite_direction_offset)
		sprite_angkasa.rotation = lerp_angle(sprite_angkasa.rotation, final_target_angle, rotation_speed * delta)
		if collision:
			collision.rotation = sprite_angkasa.rotation
	elif sprite_angkasa and lock_on_comp:
		var data_lock = lock_on_comp.dapatkan_sudut_pandangan(input_terhad)
		
		if data_lock.has_target:
			var final_target_angle: float = data_lock.angle + deg_to_rad(sprite_direction_offset)
			sprite_angkasa.rotation = lerp_angle(sprite_angkasa.rotation, final_target_angle, rotation_speed * delta)
			if collision:
				collision.rotation = sprite_angkasa.rotation


func _tambah_jarak_skill(jarak_px: float, sm) -> void:
	_jarak_skill += maxf(jarak_px, 0.0)
	while _jarak_skill >= 10000.0:
		_jarak_skill -= 10000.0
		sm.call("tambah_aksi", "travel", 1)
