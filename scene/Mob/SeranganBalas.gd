extends Node

const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")

# ==========================================================
# SERANGAN BALAS HUSK
#
# Setiap HuskLurker yang dibunuh di mana-mana menaikkan threat 1%.
# Serangan dijadualkan 3 minit selepas bunuhan pertama; bila tiba
# masanya, bilangan penyerang ikut threat semasa (lihat StorThreat).
# Threat dan baki masa disimpan ke cakera, jadi ia kekal selepas game
# ditutup. Selepas gelombang, pemasa hanya bermula semula apabila
# pemain membunuh husk lagi.
#
# Nod ini duduk dalam level_3.tscn (bukan autoload) supaya ia pasti
# dimuatkan pada semua peranti.
# ==========================================================

signal serangan_dijadualkan(masa_serang: float)
signal serangan_bermula(bilangan: int)

# Jarak penyerang dianggap sudah tiba di pangkalan.
const JEJARI_TIBA: float = 26.0

# Pusat pangkalan pemain (kawasan bina di atas asteroid).
@export var posisi_pangkalan: Vector2 = Vector2(141.0, 228.0)
# Penyerang muncul di keliling batu asteroid yang pemain guna sebagai pangkalan:
# sedikit di luar tepi batu, jadi mereka datang dari semua arah.
@export var tambahan_jarak_spawn: float = 140.0
@export var jarak_min_spawn: float = 80.0
@export var jejari_kolider_spawn: float = 10.0
@export # Penyerang gelombang guna HuskLurker Raider (hijau, lendir kuning, tiada drop).
var scene_penyerang: PackedScene = preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")

var _simpan_tick: float = 2.0
var _scene_jejari: PackedScene = null
var _jejari_spawn_nilai: float = 0.0

# Kiraan dan baki masa disimpan pada stor static (dikongsi menu threat),
# supaya menu tetap menunjukkan angka terbaru walaupun nilai di sini hilang.

func _mp_klien() -> bool:
	var net = get_node_or_null("/root/NetworkManager")
	return net != null and bool(net.get("aktif")) and not bool(net.get("mod_server"))

func _mp_server() -> bool:
	var net = get_node_or_null("/root/NetworkManager")
	if net == null:
		return false
	return bool(net.get("mod_server"))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if _mp_server():
		# Multiplayer server: matikan ancaman raider menyerang base player buat sementara.
		StorThreat.pakai_server(0, -1.0)
		return
	if _mp_klien():
		# Klien multiplayer: threat, pemasa dan raider ditentukan server.
		StorThreat.pakai_server(0, -1.0)
		return
	# Sambung semula threat + baki masa yang disimpan sebelum ini.
	StorThreat.muat()
	if StorThreat.masa_serang >= 0.0:
		print("SeranganBalas: sambung pemasa, baki %.1f saat (threat %d%%)" % [StorThreat.masa_serang, StorThreat.peratus()])

# Dipanggil oleh HuskLurker yang tumbang. Setiap bunuhan dikira,
# tidak kira di mana husk itu dibunuh. Posisi dikekalkan dalam
# tandatangan untuk keserasian pemanggil.
func daftar_bunuh_husk(_posisi: Vector2 = Vector2.ZERO) -> void:
	if _mp_klien() or _mp_server():
		return
	# StorThreat.daftar_bunuh() (dipanggil HuskLurker) sudah menaikkan threat dan
	# memulakan pemasa kalau belum berjalan; di sini kita cuma beri notis.
	if StorThreat.masa_serang > 0.0:
		print("SeranganBalas: threat %d%%, serangan balas dalam %.0f saat" % [StorThreat.peratus(), StorThreat.masa_serang])
		emit_signal("serangan_dijadualkan", StorThreat.masa_serang)


func _process(delta: float) -> void:
	if _mp_server():
		return
	if _mp_klien():
		# Klien hanya papar kiraan detik; server yang lancarkan gelombang dan
		# menghantar state rasmi melalui snapshot "musuh".
		if StorThreat.masa_serang >= 0.0:
			StorThreat.masa_serang = maxf(StorThreat.masa_serang - delta, 0.0)
		return
	if StorThreat.masa_serang < 0.0:
		return

	StorThreat.masa_serang -= delta
	if StorThreat.masa_serang <= 0.0:
		_lancar_serangan()
		return

	# Simpan baki masa sekali-sekala supaya pemasa kekal selepas game ditutup.
	_simpan_tick -= delta
	if _simpan_tick <= 0.0:
		_simpan_tick = 2.0
		StorThreat.simpan()

# Butang Ready di menu threat: lancar gelombang yang menunggu sekarang,
# tanpa tunggu pemasa 3 minit habis. Pulang true kalau penyerang keluar.
func lancar_sekarang() -> bool:
	if _mp_server():
		return false
	if _mp_klien():
		var net = get_node_or_null("/root/NetworkManager")
		if net != null and bool(net.get("aktif")) and bool(net.get("is_ready")):
			net.call("send", {"type": "serangan_ready"})
			print("SeranganBalas: minta server lancar gelombang")
			return true
		return false
	# Tiada gelombang menunggu (pemasa -1) atau belum ada bunuhan: jangan apa-apa.
	if StorThreat.masa_serang < 0.0 or StorThreat.bunuh <= 0:
		return false
	if StorThreat.bilangan_raider() <= 0:
		StorThreat.selesai_gelombang()
		return false
	print("SeranganBalas: pemain tekan Ready, gelombang dilancarkan lebih awal")
	return _lancar_serangan()

# Hantar semua penyerang terkumpul ke pangkalan.
# Bilangan penyerang ikut threat semasa (10% = 1 ... 100% = 6).
# Pulang true kalau sekurang-kurangnya satu penyerang benar-benar keluar.
func _lancar_serangan() -> bool:
	if _mp_klien():
		return false
	var jumlah: int = StorThreat.bilangan_raider()

	if jumlah <= 0:
		StorThreat.selesai_gelombang()
		return false

	# Guna induk sendiri (level pemain). Di server headless, current_scene ialah
	# nod Server, bukan dunia, jadi penyerang mesti masuk ke dalam dunia juga.
	var scene_utama := get_parent() as Node
	if scene_utama == null:
		scene_utama = get_tree().current_scene
	var bekas: Node = null
	if scene_utama != null:
		bekas = scene_utama.get_node_or_null("Y_Sort_Container")
		# Kalau scene ini tiada Y_Sort_Container, guna scene utama terus.
		if bekas == null:
			bekas = scene_utama
	if bekas == null or scene_penyerang == null:
		# Bukan dalam level permainan (contoh: menu) - cuba lagi sekejap lagi.
		print("SeranganBalas: tiada scene/penyerang, cuba lagi (scene=", scene_utama, ")")
		StorThreat.masa_serang = 1.0
		return false

	# Penyerang muncul di keliling asteroid yang ada pangkalan pemain, bukan
	# dekat player. Dari situ mereka menyerang dinding/lantai/pintu/perabot.
	var kawasan: Dictionary = _kawasan_pangkalan()
	var pusat_asteroid: Vector2 = kawasan.get("pusat", posisi_pangkalan)
	var jejari_asteroid: float = float(kawasan.get("jejari", 120.0))
	var pusat_bina: Vector2 = kawasan.get("pusat_bina", pusat_asteroid)

	var berjaya_spawn: int = 0
	for i in range(jumlah):
		var posisi_spawn: Vector2 = _posisi_spawn(i, jumlah, pusat_asteroid, jejari_asteroid)
		if not posisi_spawn.is_finite():
			continue
		var penyerang := scene_penyerang.instantiate() as Node2D
		if penyerang == null:
			continue
		# Mod penyerang: abaikan sarang/zon dungeon, tuju pangkalan pemain.
		penyerang.set("mod_penyerang", true)
		penyerang.set("posisi_pangkalan", pusat_bina)
		bekas.add_child(penyerang)
		penyerang.global_position = posisi_spawn
		if not penyerang.is_in_group("Raider"):
			AnimasiMasukRef.mainkan(penyerang, AnimasiMasukRef.jenis_mob(penyerang))
		berjaya_spawn += 1
		print("SeranganBalas: penyerang muncul di ", penyerang.global_position, " (pangkal ", pusat_bina, ")")

	if berjaya_spawn <= 0:
		print("SeranganBalas: tiada titik spawn selamat, cuba lagi 2 saat")
		StorThreat.masa_serang = 2.0
		return false
	print("SeranganBalas: %d penyerang husk muncul di keliling asteroid %s (threat %d%%)" % [berjaya_spawn, pusat_asteroid, StorThreat.peratus()])
	# Gelombang sudah dilancarkan: pemasa berhenti, threat dikekalkan untuk
	# gelombang seterusnya yang bermula pada bunuhan husk berikutnya.
	StorThreat.selesai_gelombang()
	serangan_bermula.emit(berjaya_spawn)
	return true

# ==========================================
# SIMPAN / MUAT RAIDER
# ==========================================
# Raider hanya wujud daripada sistem serangan balas (tiada spawner yang
# memulihkannya), jadi posisi dan HP setiap raider yang masih hidup disimpan
# dalam slot. Husk biasa tidak disimpan di sini kerana MobSpawner sudah uruskan.
func dapatkan_data_save() -> Dictionary:
	var penyerang: Array = []
	for nod in get_tree().get_nodes_in_group("Raider"):
		var raider := nod as Node2D
		if raider == null or not is_instance_valid(raider) or raider.is_queued_for_deletion():
			continue
		if bool(raider.get("sedang_mati")):
			continue
		penyerang.append({
			"pos_x": raider.global_position.x,
			"pos_y": raider.global_position.y,
			"hp": int(raider.get("hp")),
		})
	return {"penyerang": penyerang}


func muat_data_save(data: Dictionary) -> void:
	var senarai_mentah: Variant = data.get("penyerang", [])
	if not (senarai_mentah is Array) or scene_penyerang == null:
		return
	var senarai: Array = senarai_mentah
	var scene_utama := get_parent() as Node
	if scene_utama == null:
		scene_utama = get_tree().current_scene
	if scene_utama == null:
		return
	var bekas: Node = scene_utama.get_node_or_null("Y_Sort_Container")
	if bekas == null:
		bekas = scene_utama

	# Buang raider sedia ada supaya load tidak mencipta pendua.
	for nod in get_tree().get_nodes_in_group("Raider"):
		if nod is Node and is_instance_valid(nod):
			nod.queue_free()

	var pusat_bina: Vector2 = posisi_pangkalan
	var grid := get_tree().get_first_node_in_group("BuildGrid")
	if grid != null and grid.has_method("pusat_binaan"):
		var pusat: Vector2 = grid.call("pusat_binaan")
		if pusat != Vector2.ZERO:
			pusat_bina = pusat

	for data_raider: Dictionary in senarai:
		var raider := scene_penyerang.instantiate() as Node2D
		if raider == null:
			continue
		raider.set("mod_penyerang", true)
		raider.set("posisi_pangkalan", pusat_bina)
		# Raider yang disimpan sudah pernah muncul: jangan ulang animasi teleport.
		raider.set("muncul_terus", true)
		bekas.add_child(raider)
		raider.global_position = Vector2(
			float(data_raider.get("pos_x", 0.0)),
			float(data_raider.get("pos_y", 0.0)))
		var hp_simpan: int = int(data_raider.get("hp", 0))
		if hp_simpan > 0:
			raider.set("hp", mini(hp_simpan, int(raider.get("max_hp"))))
	print("[SeranganBalas] %d raider dipulihkan dari simpanan" % senarai.size())


# Pusat dan jejari asteroid pangkalan, serta pusat binaan pemain di atasnya.
# Asteroid dipilih yang paling hampir dengan pusat binaan (atau posisi pangkalan
# lalai kalau pemain belum membina apa-apa).
func _kawasan_pangkalan() -> Dictionary:
	var pusat_bina: Vector2 = posisi_pangkalan
	var grid := get_tree().get_first_node_in_group("BuildGrid")
	if grid != null and grid.has_method("pusat_binaan"):
		var pusat: Vector2 = grid.call("pusat_binaan")
		if pusat != Vector2.ZERO:
			pusat_bina = pusat

	var asteroid: Node2D = null
	var jarak_terbaik := INF
	for calon in get_tree().get_nodes_in_group("Asteroid"):
		var nod := calon as Node2D
		if nod == null or not is_instance_valid(nod):
			continue
		var jarak: float = nod.global_position.distance_to(pusat_bina)
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			asteroid = nod

	if asteroid == null:
		return {"pusat": pusat_bina, "jejari": 120.0, "pusat_bina": pusat_bina}
	var jejari: float = float(asteroid.get("jejari"))
	if jejari <= 0.0:
		jejari = 120.0
	return {"pusat": asteroid.global_position, "jejari": jejari, "pusat_bina": pusat_bina}

# Player pemain (group "Player" atau nod SpaceShip dalam scene semasa).
func _cari_player() -> Node2D:
	var player: Node2D = get_tree().get_first_node_in_group("Player") as Node2D
	if player == null:
		var scene_utama := get_tree().current_scene
		if scene_utama != null:
			player = scene_utama.find_child("SpaceShip", true, false) as Node2D
	# Pemain mati masih dalam scene: jangan diserang.
	if not SasaranPemain.hidup(player):
		return null
	return player

# Titik spawn rawak di keliling asteroid (sedikit di luar tepi batu) supaya
# penyerang datang dari semua arah. Jika titik terkena dinding, cuba sudut lain
# supaya penyerang tidak tersangkut dalam batu.
func _jejari_spawn_berkesan() -> float:
	if scene_penyerang == _scene_jejari and _jejari_spawn_nilai > 0.0:
		return _jejari_spawn_nilai
	_scene_jejari = scene_penyerang
	if scene_penyerang != null:
		_jejari_spawn_nilai = JenisMob.jejari_kolider_scene(scene_penyerang)
	else:
		_jejari_spawn_nilai = maxf(1.0, jejari_kolider_spawn)
	return _jejari_spawn_nilai

func _dunia_fizik() -> World2D:
	if not is_inside_tree():
		return null
	var vp := get_viewport()
	return vp.find_world_2d() if vp != null else null

func _posisi_spawn(indeks: int, jumlah: int, pusat: Vector2, jejari: float) -> Vector2:
	var jumlah_selamat: int = maxi(1, jumlah)
	# Cuba sudut rawak dahulu, kemudian semua arah penuh. Titik yang jatuh
	# dalam zon larangan, benda pejal atau atas mob lain ditolak.
	for _cubaan in range(60):
		var sudut: float = TAU * float(indeks) / float(jumlah_selamat) + randf_range(-0.5, 0.5)
		var jarak: float = jejari + randf_range(jarak_min_spawn, maxf(jarak_min_spawn, tambahan_jarak_spawn))
		var calon: Vector2 = pusat + Vector2.RIGHT.rotated(sudut) * jarak
		if _posisi_sah(calon):
			return calon
	# Cuba sekeliling penuh pada jarak tetap.
	for i in range(24):
		var sudut_penuh: float = TAU * float(i) / 24.0
		var calon2: Vector2 = pusat + Vector2.RIGHT.rotated(sudut_penuh) \
			* (jejari + maxf(jarak_min_spawn, tambahan_jarak_spawn))
		if _posisi_sah(calon2):
			return calon2
	# Tiada titik selamat: jangan spawn di atas benda lain.
	return Vector2.INF

# Titik spawn sah: tiada benda pejal, tiada zon larangan, bukan atas pemain/mob.
func _posisi_sah(titik: Vector2) -> bool:
	var jejari := _jejari_spawn_berkesan()
	if _dalam_dinding(titik, jejari):
		return false
	var dunia := _dunia_fizik()
	if ZonBinaan.bulatan_kena_zon(dunia, titik, jejari):
		return false
	if is_inside_tree():
		for nod in get_tree().get_nodes_in_group("Player"):
			if nod is Node2D and not nod.is_queued_for_deletion():
				if (nod as Node2D).global_position.distance_to(titik) < 120.0:
					return false
		if JenisMob.terlalu_dekat_mob_lain(get_tree(), titik, jejari):
			return false
	return true

func _dalam_dinding(titik: Vector2, jejari: float = -1.0) -> bool:
	var r: float = _jejari_spawn_berkesan() if jejari < 0.0 else jejari
	return JenisMob.bertindih_benda_pejal(_dunia_fizik(), titik, r)
