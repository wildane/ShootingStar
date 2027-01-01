extends RefCounted

## Peraturan aksi dalam kawasan gelap TheAquaHusk (SP & MP).
## - Tembakan hanya boleh mengenai sasaran yang berada dalam suluhan
##   Flashlight (KegelapanAquaHusk.disuluh_flashlight) atau lampu Gun yang
##   sedang menembak itu sendiri bila pemain atau sasaran berada dalam gelap.
## - Harvest/scrap dan lombong/gali batu disekat dalam gelap, tetapi boleh
##   bila sasaran disuluh Flashlight atau lampu Gun (mana-mana tangan yang
##   memegang lampu), ATAU berada dalam bulatan cahaya kecil keliling pemain
##   yang menyala (jarak pusat pemain ke sasaran <= 35.2 px). Alat aksi
##   (Pickaxe/Drill) di tangan lagi satu tidak memerlukan tangan kosong;
##   syarat tangan kosong hanya untuk Broken Wall Console. Broken Wall Console
##   juga dikira disuluh oleh bulatan cahaya kecil keliling pemain.
## - Server MP menggunakan peraturan yang sama melalui state klien.

const DropComponentRef := preload("res://scene/Mob/DropComponent.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

const GROUP_KAWASAN: String = "KegelapanAquaHusk"
const ID_FLASHLIGHT: String = "item_0047"
const ID_GUN: String = "item_0043"
const TEKS_HARVEST: String = "Can't harvest in the dark"
const TEKS_LOMBONG: String = "Can't mine in the dark"
const TEKS_SCRAP: String = "Can't scrap in the dark"
const TEKS_TANGAN: String = "Needs one free hand"
const JARAK_CAHAYA: float = 300.0
## Jejari lalai bulatan cahaya kecil keliling pemain (sama dengan PointLight2D
## `lampu_bulat`: separuh tekstur 128 px x SKALA_BULATAN 0.55 = 35.2 px).
## Nilai sebenar diambil daripada kawasan (jejari_bulatan()) bila ada.
const JEJARI_BULATAN_LALAI: float = 128.0 * 0.5 * 0.55
## Jarak dekat: pusat sasaran boleh jatuh di luar kon sempit kerana muncung
## Flashlight/Gun berofset dari pusat pemain. Kon dari pusat pemain dipakai
## sebagai sandaran (SP, klien MP dan server MP) pada jarak ini.
const JARAK_KON_DEKAT: float = 32.0
const SUDUT_SEPARUH: float = 0.4537856
const BILANGAN_RAY: int = 11
const MASK_SOLID: int = 2 | 8 | 16 | 32
const SKALA_FLASHLIGHT: float = 0.037
const SKALA_VISUAL_FLASHLIGHT: float = 1.45
const MUNCUNG_X: float = 95.0
const OFFSET_BASE: Vector2 = Vector2(-0.8, -14.9)
const OFFSET_ANGKASA: Vector2 = Vector2(-0.8, 1.1)
const ANCHOR_BASE_KANAN: Vector2 = Vector2(-198.0, -15.0)
const ANCHOR_BASE_KIRI: Vector2 = Vector2(198.0, -15.0)
const ANCHOR_ANGKASA_KANAN: Vector2 = Vector2(200.0, -50.0)
const ANCHOR_ANGKASA_KIRI: Vector2 = Vector2(-200.0, -50.0)

static func _kawasan_sah(nod: Variant) -> bool:
	return nod != null and is_instance_valid(nod) and nod is Node \
		and (nod as Node).has_method("dalam_kawasan") \
		and (nod as Node).has_method("disuluh_flashlight")

static func kawasan_di_tree(pokok: SceneTree) -> Node:
	if pokok == null:
		return null
	for nod in pokok.get_nodes_in_group(GROUP_KAWASAN):
		if _kawasan_sah(nod):
			return nod as Node
	if pokok.root != null:
		var jumpa := _cari_kawasan_rekursif(pokok.root)
		if jumpa != null:
			return jumpa
	return null

static func _cari_kawasan_rekursif(nod: Node) -> Node:
	if nod == null or not is_instance_valid(nod):
		return null
	if _kawasan_sah(nod):
		return nod
	for anak in nod.get_children():
		var jumpa := _cari_kawasan_rekursif(anak)
		if jumpa != null:
			return jumpa
	return null

static func kawasan_dari(nod: Node) -> Node:
	if nod == null or not is_instance_valid(nod) or not nod.is_inside_tree():
		return null
	return kawasan_di_tree(nod.get_tree())

static func kawasan_dari_dunia(dunia: Node) -> Node:
	if dunia == null or not is_instance_valid(dunia):
		return null
	if dunia.is_inside_tree():
		var k := kawasan_di_tree(dunia.get_tree())
		if k != null:
			return k
	return _cari_kawasan_rekursif(dunia)

static func dalam_kawasan_di(kawasan: Node, pos: Vector2) -> bool:
	if not _kawasan_sah(kawasan):
		return false
	return bool(kawasan.call("dalam_kawasan", pos))

## Sempadan kapal TheAquaHusk: kapal tidak boleh berada di dalam kawasan
## gelap (sempadan yang sama dengan pemain berjalan kaki). Pemain berjalan
## kaki tidak menggunakan semakan ini dan masih boleh masuk seperti biasa.
## Dipakai SP, klien MP dan server MP.
static func kapal_boleh_di(kawasan: Node, pos: Vector2) -> bool:
	if not _kawasan_sah(kawasan):
		return true
	return not dalam_kawasan_di(kawasan, pos)

static func kapal_boleh_ke(nod: Node, pos: Vector2) -> bool:
	var kawasan := kawasan_dari(nod)
	if kawasan == null:
		return true
	return kapal_boleh_di(kawasan, pos)

static func server_kapal_boleh(server: Object, pos: Vector2) -> bool:
	var kawasan := server_kawasan(server)
	if kawasan == null:
		return true
	return kapal_boleh_di(kawasan, pos)

## Benar bila pemain berada dalam kawasan gelap. Peraturan gelap ikut ID
## lapisan kawasan pemain (ID 1 = dalam TheAquaHusk), bukan semata-mata posisi
## dalam rect KawasanGelap. Pemain tanpa medan ID (ujian lama) guna posisi.
static func ada_dalam_gelap(pemain: Node2D, pos_sasaran: Vector2) -> bool:
	if pemain != null and is_instance_valid(pemain) and ("id_lapisan_kawasan" in pemain):
		return int(pemain.get("id_lapisan_kawasan")) == LapisanRef.ID_AQUA
	var kawasan := kawasan_dari(pemain)
	if kawasan == null:
		return false
	return dalam_kawasan_di(kawasan, pemain.global_position) \
		or dalam_kawasan_di(kawasan, pos_sasaran)

## Tembakan pemain tempatan boleh mengenai sasaran (SP & klien MP).
## Di luar kawasan gelap tiada sekatan.
static func tembakan_boleh_mengenai(pemain: Node2D, sasaran: Node2D, tangan_gun: String = "") -> bool:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return true
	if sasaran == null or not is_instance_valid(sasaran) or not (sasaran is Node2D):
		return true
	# Pemain dan sasaran mesti sama ID lapisan kawasan. Peluru dari bumbung
	# (ID 0) tidak boleh mengenai mob dalam TheAquaHusk (ID 1), dan sebaliknya.
	if not LapisanRef.sama_lapisan(pemain, sasaran):
		return false
	return tembakan_boleh_mengenai_posisi(pemain, (sasaran as Node2D).global_position, tangan_gun)

static func tembakan_boleh_mengenai_posisi(pemain: Node2D, pos_sasaran: Vector2,
		tangan_gun: String = "", sasaran: Node = null) -> bool:
	var kawasan := kawasan_dari(pemain)
	if kawasan == null:
		return true
	# Peraturan gelap ikut ID lapisan pemain, bukan posisi dalam rect.
	if not ada_dalam_gelap(pemain, pos_sasaran):
		return true
	if kawasan.has_method("disuluh_untuk_tembakan"):
		return bool(kawasan.call("disuluh_untuk_tembakan", pos_sasaran, tangan_gun, sasaran))
	return bool(kawasan.call("disuluh_flashlight", pos_sasaran))

## Benar bila sasaran disuluh cahaya pemain untuk aksi harvest/scrap/lombong:
## Flashlight atau lampu Gun yang berfungsi, dari mana-mana tangan. Alat aksi
## (Pickaxe/Drill) di tangan lagi satu tidak menghalang. `sasaran` ialah nod
## objek supaya collider pejal objek itu sendiri tidak memotong kon lampu.
static func disuluh_untuk_aksi(pemain: Node2D, pos_sasaran: Vector2,
		sasaran: Node = null) -> bool:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return false
	if tembakan_boleh_mengenai_posisi(pemain, pos_sasaran, "left_hand", sasaran) \
			or tembakan_boleh_mengenai_posisi(pemain, pos_sasaran, "right_hand", sasaran):
		return true
	var kawasan := kawasan_dari(pemain)
	if kawasan != null and kawasan.has_method("disuluh_bulatan") \
			and bool(kawasan.call("disuluh_bulatan", pos_sasaran)):
		return true
	return false

## Harvest/scrap/lombong tempatan: disekat hanya bila pemain atau sasaran
## dalam gelap dan sasaran tidak disuluh Flashlight/lampu Gun.
static func aksi_disekat_gelap(pemain: Node2D, pos_sasaran: Vector2,
		sasaran: Node = null) -> bool:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return false
	if not ada_dalam_gelap(pemain, pos_sasaran):
		return false
	return not disuluh_untuk_aksi(pemain, pos_sasaran, sasaran)

## Broken Wall Console dalam gelap: boleh di-harvest bila konsol disuluh kon
## Flashlight atau lampu Gun yang berfungsi, ATAU berada dalam bulatan cahaya
## kecil keliling pemain (`lampu_bulat`) yang menyala. Lampu Gun diterima dari
## mana-mana tangan yang memegangnya. Tangan kosong disemak berasingan oleh
## pemanggil. Pulang true bila masih perlu disekat.
static func konsol_disekat_gelap(pemain: Node2D, pos_sasaran: Vector2) -> bool:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return false
	if not ada_dalam_gelap(pemain, pos_sasaran):
		return false
	# Cuba kedua-dua tangan: Flashlight diterima tanpa ikut tangan, lampu Gun
	# pula hanya untuk tangan yang benar-benar memegang Gun berlampu itu.
	if tembakan_boleh_mengenai_posisi(pemain, pos_sasaran, "left_hand") \
			or tembakan_boleh_mengenai_posisi(pemain, pos_sasaran, "right_hand"):
		return false
	# Bulatan cahaya kecil keliling pemain (SP & klien MP): hanya aktif bila
	# lampu menyala, ikut jarak sebenar lampu_bulat dalam kawasan.
	var kawasan := kawasan_dari(pemain)
	if kawasan != null and kawasan.has_method("disuluh_bulatan") \
			and bool(kawasan.call("disuluh_bulatan", pos_sasaran)):
		return false
	return true

static func pemain_tempatan_dari(nod: Node) -> Node2D:
	if nod == null or not is_instance_valid(nod) or not nod.is_inside_tree():
		return null
	for p in nod.get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", true)):
			return p as Node2D
	return null

static func _teks_aksi(aksi: String) -> String:
	if aksi == "lombong":
		return TEKS_LOMBONG
	if aksi == "scrap":
		return TEKS_SCRAP
	if aksi == "tangan":
		return TEKS_TANGAN
	return TEKS_HARVEST

## Popup tolak yang sama untuk semua aksi yang disekat kegelapan. Dihadkan
## supaya cubaan berulang setiap frame tidak membanjiri skrin.
static func tunjuk_tolak(pemain: Node2D, aksi: String, pos: Vector2) -> void:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return
	# Proksi pemain jauh / bot / NPC bukan pemain tempatan: popup tolak tidak
	# boleh dipaparkan pada skrin pemain lain.
	if pemain.has_meta("local") and not bool(pemain.get_meta("local")):
		return
	var kini := Time.get_ticks_msec()
	var akhir := int(pemain.get_meta("suluhan_tolak_masa", -100000))
	if kini - akhir < 700:
		return
	pemain.set_meta("suluhan_tolak_masa", kini)
	DropComponentRef.tunjuk_popup_terapung(null, _teks_aksi(aksi), pos, pemain,
		DropComponentRef.WARNA_POPUP_TOLAK)

## Tolak aksi tempatan: papar popup dan pulang true bila aksi disekat.
static func tolak_jika_gelap(pemain: Node2D, aksi: String, pos_sasaran: Vector2,
		sasaran: Node = null) -> bool:
	if not aksi_disekat_gelap(pemain, pos_sasaran, sasaran):
		return false
	tunjuk_tolak(pemain, aksi, pos_sasaran)
	return true

# ==========================================================
# Server MP: sahkan menggunakan state klien (logik sama)
# ==========================================================

static func server_kawasan(server: Object) -> Node:
	if server == null:
		return null
	var dunia = server.get("_dunia")
	if dunia == null or not is_instance_valid(dunia) or not (dunia is Node):
		return null
	return kawasan_dari_dunia(dunia as Node)

static func server_tolak(server: Object, id_klien: int, aksi: String) -> void:
	if server == null:
		return
	if not server.has_method("_hantar"):
		return
	server.call("_hantar", id_klien, {
		"type": "kesan", "kesan": "status_popup",
		"id": str(id_klien), "teks": _teks_aksi(aksi),
	})

static func server_pos_pemain(klien: Dictionary) -> Vector2:
	return klien.get("pos", Vector2.ZERO)

## Benar bila nod sasaran membawa ID lapisan kawasan yang eksplisit.
static func ada_lapisan_sasaran(sasaran: Node) -> bool:
	if sasaran == null or not is_instance_valid(sasaran):
		return false
	return ("id_lapisan_kawasan" in sasaran) \
		or sasaran.has_meta(LapisanRef.META_ID_LAPISAN)

## Benar bila sasaran eksplisit berada pada lapisan berbeza daripada pemain.
## Sasaran tanpa ID lapisan (SP/ujian lama) tidak dianggap berbeza.
static func sasaran_lapisan_asing(pemain: Node, sasaran: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	if not ada_lapisan_sasaran(sasaran):
		return false
	return LapisanRef.id_dari_nod(pemain) != LapisanRef.id_dari_nod(sasaran)

## Benar bila pemain atau sasaran berada dalam kawasan gelap di dunia server.
static func server_ada_dalam_gelap(server: Object, klien: Dictionary, pos_sasaran: Vector2) -> bool:
	if typeof(klien) == TYPE_DICTIONARY and klien.has("id_lapisan_kawasan"):
		return int(klien.get("id_lapisan_kawasan", 0)) == LapisanRef.ID_AQUA
	# Rekod bot/NPC lama tanpa id_lapisan_kawasan: mereka di lapisan luar (0)
	# lalai, bukan gelap hanya kerana kedudukan dalam rect kawasan gelap.
	if typeof(klien) == TYPE_DICTIONARY:
		var jenis := str(klien.get("jenis_sambungan", ""))
		var em := str(klien.get("email", "")).strip_edges().to_lower()
		if jenis == "npc" or em == "npc.pesa@shootingstar.test" or em == "bot@shootingstar.test":
			return false
	var kawasan := server_kawasan(server)
	if kawasan == null:
		return false
	var pos_pemain: Vector2 = server_pos_pemain(klien)
	return dalam_kawasan_di(kawasan, pos_pemain) or dalam_kawasan_di(kawasan, pos_sasaran)

## Benar bila klien menyuluh sasaran untuk harvest/scrap/lombong dengan
## Flashlight atau lampu Gun (mana-mana tangan; tiada syarat tangan kosong),
## atau sasaran berada dalam bulatan cahaya kecil keliling pemain.
static func server_disuluh_untuk_aksi(server: Object, klien: Dictionary,
		pos_sasaran: Vector2, sasaran: Node = null) -> bool:
	if typeof(klien) != TYPE_DICTIONARY:
		return false
	if server_tembakan_klien_boleh(server, klien, pos_sasaran, "left_hand", null, sasaran) \
			or server_tembakan_klien_boleh(server, klien, pos_sasaran, "right_hand", null, sasaran):
		return true
	return server_klien_dalam_bulatan(server, klien, pos_sasaran)

## Harvest/scrap/lombong server: disekat hanya bila pemain atau sasaran dalam
## gelap dan sasaran tidak disuluh Flashlight/lampu Gun.
static func server_aksi_disekat(server: Object, klien: Dictionary,
		pos_sasaran: Vector2, sasaran: Node = null) -> bool:
	if typeof(klien) != TYPE_DICTIONARY:
		return false
	if not server_ada_dalam_gelap(server, klien, pos_sasaran):
		return false
	return not server_disuluh_untuk_aksi(server, klien, pos_sasaran, sasaran)

static func server_arah_hadap(klien: Dictionary) -> Vector2:
	var angkasa: bool = str(klien.get("state", "base")) == "angkasa"
	var rotasi: float = float(klien.get("rot", 0.0)) + float(klien.get("rot_visual", 0.0))
	var offset: float = PI * 0.5 if angkasa else -PI * 0.5
	var arah: Vector2 = Vector2.RIGHT.rotated(rotasi - offset)
	if arah.length() <= 0.001:
		return Vector2.DOWN
	return arah.normalized()

## Collider kepunyaan mob (badan atau anak seperti Penghalang husk).
## Kon cahaya tidak boleh dipotong oleh collide mob sendiri/hUSK lain.
static func _collider_mob(collider: Variant) -> bool:
	if collider == null or not (collider is Node) or not is_instance_valid(collider):
		return false
	var n: Node = collider as Node
	while n != null:
		if n.is_in_group("enemy") or n.is_in_group("enemy_mp"):
			return true
		n = n.get_parent()
	return false

## Collider badan pejal Broken Wall Console (BadanPejal di bawah nod konsol).
## Kon cahaya tidak boleh dipotong oleh badan konsol itu sendiri, sama macam
## peluru tidak tersekat olehnya semasa menyuluh konsol.
static func _collider_konsol(collider: Variant) -> bool:
	if collider == null or not (collider is Node) or not is_instance_valid(collider):
		return false
	var n: Node = collider as Node
	while n != null:
		if n.is_in_group("BrokenWallConsole"):
			return true
		n = n.get_parent()
	return false


## Collider kepunyaan sasaran aksi (meteor/batu/kapal dll): kon cahaya tidak
## boleh dipotong oleh badan pejal sasaran itu sendiri, supaya pusat sasaran
## masih dikira disuluh walaupun permukaan depannya terkena raycast.
static func _collider_sasaran(collider: Variant, sasaran: Node) -> bool:
	if sasaran == null or not is_instance_valid(sasaran):
		return false
	if collider == null or not (collider is Node) or not is_instance_valid(collider):
		return false
	var n: Node = collider as Node
	if n == sasaran:
		return true
	return sasaran.is_ancestor_of(n)


static func _raycast_tanpa_mob(ruang: PhysicsDirectSpaceState2D, asal: Vector2,
		hujung: Vector2, sasaran: Node = null) -> Dictionary:
	if ruang == null:
		return {}
	var q := PhysicsRayQueryParameters2D.create(asal, hujung)
	q.collision_mask = MASK_SOLID
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var kena: Dictionary = ruang.intersect_ray(q)
	var dikecualikan: Array[RID] = []
	var cubaan := 0
	while not kena.is_empty() and cubaan < 8:
		var col = kena.get("collider", null)
		if (not _collider_mob(col) and not _collider_konsol(col) \
				and not _collider_sasaran(col, sasaran)) \
				or not (col is CollisionObject2D):
			break
		var rid: RID = (col as CollisionObject2D).get_rid()
		if dikecualikan.has(rid):
			break
		dikecualikan.append(rid)
		q.exclude = dikecualikan
		kena = ruang.intersect_ray(q)
		cubaan += 1
	return kena


## Poligon kon cahaya dalam koordinat dunia. Raycast mengabaikan collider mob
## (termasuk Penghalang husk pada layer 16) supaya sasaran dalam kon tidak
## memotong konnya sendiri.
static func poly_kon_ruang(ruang: PhysicsDirectSpaceState2D, asal: Vector2,
		arah: Vector2, sasaran: Node = null) -> PackedVector2Array:
	var poly := PackedVector2Array()
	poly.append(asal)
	for i in BILANGAN_RAY:
		var t: float = ((float(i) / float(maxi(BILANGAN_RAY - 1, 1))) - 0.5) * 2.0
		var a: Vector2 = arah.rotated(t * SUDUT_SEPARUH)
		var hujung: Vector2 = asal + a * JARAK_CAHAYA
		var jarak: float = JARAK_CAHAYA
		if ruang != null:
			var kena: Dictionary = _raycast_tanpa_mob(ruang, asal, hujung, sasaran)
			if not kena.is_empty():
				var titik: Vector2 = kena.get("position", hujung)
				jarak = clampf(asal.distance_to(titik), 0.0, JARAK_CAHAYA)
		poly.append(asal + a * jarak)
	return poly


static func server_tangan_flashlight(klien: Dictionary) -> String:
	var tw = klien.get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		return ""
	var dura = klien.get("tool_weapon_dura", {})
	if typeof(dura) != TYPE_DICTIONARY:
		dura = {}
	for slot in ["left_hand", "right_hand"]:
		if str((tw as Dictionary).get(slot, "")) != ID_FLASHLIGHT:
			continue
		if int((dura as Dictionary).get(slot, 100)) <= 0:
			continue
		return slot
	return ""

## Tangan yang memegang Gun berlampu (upgrade lamp) dengan durability > 0.
## Benar bila slot tangan itu memegang Gun berlampu yang masih berfungsi.
static func server_gun_lampu_slot(klien: Dictionary, slot: String) -> bool:
	if slot != "left_hand" and slot != "right_hand":
		return false
	var tw = klien.get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY or str((tw as Dictionary).get(slot, "")) != ID_GUN:
		return false
	var dura = klien.get("tool_weapon_dura", {})
	if typeof(dura) == TYPE_DICTIONARY and int((dura as Dictionary).get(slot, 100)) <= 0:
		return false
	var upg = klien.get("tool_weapon_upgrade", {})
	if typeof(upg) != TYPE_DICTIONARY:
		return false
	var u = (upg as Dictionary).get(slot, {})
	return typeof(u) == TYPE_DICTIONARY and bool((u as Dictionary).get("lamp", false))


static func server_tangan_lampu_gun(klien: Dictionary) -> String:
	var tw = klien.get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		return ""
	var dura = klien.get("tool_weapon_dura", {})
	if typeof(dura) != TYPE_DICTIONARY:
		dura = {}
	var upg = klien.get("tool_weapon_upgrade", {})
	if typeof(upg) != TYPE_DICTIONARY:
		upg = {}
	for slot in ["left_hand", "right_hand"]:
		if str((tw as Dictionary).get(slot, "")) != ID_GUN:
			continue
		if int((dura as Dictionary).get(slot, 100)) <= 0:
			continue
		var u = (upg as Dictionary).get(slot, {})
		if typeof(u) == TYPE_DICTIONARY and bool((u as Dictionary).get("lamp", false)):
			return slot
	return ""

static func server_muncung_flashlight(klien: Dictionary, tangan: String) -> Vector2:
	var angkasa: bool = str(klien.get("state", "base")) == "angkasa"
	var rot_visual: float = float(klien.get("rot_visual", 0.0))
	var rot: float = float(klien.get("rot", 0.0))
	var anchor: Vector2
	if angkasa:
		anchor = ANCHOR_ANGKASA_KIRI if tangan == "left_hand" else ANCHOR_ANGKASA_KANAN
	else:
		anchor = ANCHOR_BASE_KIRI if tangan == "left_hand" else ANCHOR_BASE_KANAN
	var ofset: Vector2 = OFFSET_ANGKASA if angkasa else OFFSET_BASE
	var pos_lokal: Vector2 = (anchor + ofset).rotated(rot_visual) * SKALA_FLASHLIGHT
	var pos_pemain: Vector2 = server_pos_pemain(klien)
	var pos_pegang: Vector2 = pos_pemain + pos_lokal.rotated(rot)
	var arah: Vector2 = server_arah_hadap(klien)
	var skala_muncung: float = SKALA_FLASHLIGHT * SKALA_VISUAL_FLASHLIGHT
	return pos_pegang + arah * (MUNCUNG_X * skala_muncung)

## Muncung lampu pada pistol (padanan PistolVisual.posisi_muncung).
static func server_muncung_gun(klien: Dictionary, tangan: String) -> Vector2:
	var angkasa: bool = str(klien.get("state", "base")) == "angkasa"
	var rot_visual: float = float(klien.get("rot_visual", 0.0))
	var rot: float = float(klien.get("rot", 0.0))
	var anchor: Vector2
	if angkasa:
		anchor = ANCHOR_ANGKASA_KIRI if tangan == "left_hand" else ANCHOR_ANGKASA_KANAN
	else:
		anchor = ANCHOR_BASE_KIRI if tangan == "left_hand" else ANCHOR_BASE_KANAN
	var ofset: Vector2 = OFFSET_ANGKASA if angkasa else OFFSET_BASE
	var pos_pistol: Vector2 = (anchor + ofset).rotated(rot_visual) * SKALA_FLASHLIGHT
	var arah: Vector2 = server_arah_hadap(klien)
	var lampu_lokal: Vector2 = Vector2(82.0 + 28.0 * 0.62, 26.0)
	var hujung: Vector2 = lampu_lokal.rotated(arah.angle() - rot) * SKALA_FLASHLIGHT
	return server_pos_pemain(klien) + (pos_pistol + hujung).rotated(rot)

static func server_poly_kon(server: Object, asal: Vector2, arah: Vector2,
		sasaran: Node = null) -> PackedVector2Array:
	var ruang: PhysicsDirectSpaceState2D = null
	var dunia = server.get("_dunia") if server != null else null
	if dunia != null and is_instance_valid(dunia) and dunia is Node and (dunia as Node).is_inside_tree():
		var w2d: World2D = (dunia as Node).get_world_2d()
		if w2d != null:
			ruang = w2d.direct_space_state
	return poly_kon_ruang(ruang, asal, arah, sasaran)

static func _dalam_kon(server: Object, asal: Vector2, arah: Vector2, pos_sasaran: Vector2,
		sasaran: Node = null) -> bool:
	var ke: Vector2 = pos_sasaran - asal
	var jarak := ke.length()
	if jarak <= 0.01:
		return true
	if jarak > JARAK_CAHAYA:
		return false
	if arah.dot(ke / jarak) < cos(SUDUT_SEPARUH) - 0.001:
		return false
	var poly := server_poly_kon(server, asal, arah, sasaran)
	if poly.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(pos_sasaran, poly)


## Server mengesahkan tembakan boleh mengenai sasaran (peluru pistol/dron).
## Di luar kawasan gelap, semua tembakan dibenarkan seperti biasa.
## - Flashlight yang berfungsi menyuluh mana-mana senjata (tangan_gun bebas).
## - Lampu Gun hanya menyuluh tembakan daripada Gun yang sama (tangan sepadan);
##   jika Flashlight juga dipegang, sasaran boleh berada dalam mana-mana kon.
static func server_tembakan_boleh(server: Object, id_klien: int, pos_sasaran: Vector2,
		tangan_gun: String = "", asal_lampu: Variant = null, sasaran: Node = null) -> bool:
	if server == null:
		return true
	var semua = server.get("_klien")
	if typeof(semua) != TYPE_DICTIONARY or not (semua as Dictionary).has(id_klien):
		return true
	var klien: Dictionary = (semua as Dictionary)[id_klien]
	return server_tembakan_klien_boleh(server, klien, pos_sasaran, tangan_gun, asal_lampu, sasaran)

## Benar bila posisi sasaran perlu dinilai dengan peraturan gelap di server:
## dalam rect KawasanGelap ATAU klien berada dalam lapisan gelap (ID 1).
## Sama dengan KegelapanAquaHusk._gelap_untuk_titik untuk seluruh lantai bawah.
static func _server_gelap_untuk_titik(kawasan: Node, klien: Dictionary,
		pos_sasaran: Vector2) -> bool:
	if dalam_kawasan_di(kawasan, pos_sasaran):
		return true
	return typeof(klien) == TYPE_DICTIONARY and klien.has("id_lapisan_kawasan") \
		and int(klien.get("id_lapisan_kawasan", 0)) == LapisanRef.ID_AQUA

## Teras server_tembakan_boleh untuk satu kamus klien (dipakai juga oleh
## semakan suluhan harvest/scrap/lombong tanpa perlu id_klien).
static func server_tembakan_klien_boleh(server: Object, klien: Dictionary,
		pos_sasaran: Vector2, tangan_gun: String = "", asal_lampu: Variant = null,
		sasaran: Node = null) -> bool:
	if server == null or typeof(klien) != TYPE_DICTIONARY:
		return true
	if not server_ada_dalam_gelap(server, klien, pos_sasaran):
		return true
	var kawasan := server_kawasan(server)
	if kawasan == null:
		return true
	if not _server_gelap_untuk_titik(kawasan, klien, pos_sasaran):
		return false
	var arah := server_arah_hadap(klien)
	# 1) Flashlight (mana-mana Gun).
	var tangan_fl := server_tangan_flashlight(klien)
	if tangan_fl != "":
		var asal_fl := server_muncung_flashlight(klien, tangan_fl)
		if _dalam_kon(server, asal_fl, arah, pos_sasaran, sasaran):
			return true
	# 2) Lampu Gun yang sedang menembak; tangan mesti sepadan.
	var gun_sah: bool = server_gun_lampu_slot(klien, tangan_gun)
	if gun_sah:
		var asal_gun := server_muncung_gun(klien, tangan_gun)
		if asal_lampu is Vector2:
			var calon: Vector2 = asal_lampu as Vector2
			if calon.distance_to(server_pos_pemain(klien)) <= 24.0:
				asal_gun = calon
		if _dalam_kon(server, asal_gun, arah, pos_sasaran, sasaran):
			return true
	if tangan_fl == "" and not gun_sah:
		return false
	# Sasaran terlalu dekat: guna kon dari pusat pemain (sama seperti klien)
	# supaya ofset muncung tidak menggagalkan suluhan jarak dekat.
	if pos_sasaran.distance_to(server_pos_pemain(klien)) <= JARAK_KON_DEKAT:
		if _dalam_kon(server, server_pos_pemain(klien), arah, pos_sasaran, sasaran):
			return true
	return false

## Server menolak aksi harvest/lombong/scrap dalam gelap dan hantar popup.
static func server_tolak_aksi_gelap(server: Object, id_klien: int, aksi: String,
		pos_sasaran: Vector2, sasaran: Node = null) -> bool:
	if server == null:
		return false
	var semua = server.get("_klien")
	if typeof(semua) != TYPE_DICTIONARY or not (semua as Dictionary).has(id_klien):
		return false
	var klien: Dictionary = (semua as Dictionary)[id_klien]
	if not server_aksi_disekat(server, klien, pos_sasaran, sasaran):
		return false
	server_tolak(server, id_klien, aksi)
	return true

## Padanan server untuk Broken Wall Console: dalam gelap hanya disekat bila
## konsol tidak disuluh Flashlight atau lampu Gun klien (logik sama
## server_tembakan_boleh; lampu Gun diterima dari mana-mana tangan).
## Jejari bulatan cahaya kecil daripada kawasan dunia, sama dengan
## KegelapanAquaHusk.jejari_bulatan() (fallback 35.2 px).
static func server_jejari_bulatan(server: Object) -> float:
	var kawasan := server_kawasan(server)
	if kawasan != null and kawasan.has_method("jejari_bulatan"):
		return float(kawasan.call("jejari_bulatan"))
	return JEJARI_BULATAN_LALAI


## Benar bila klien membawa lampu yang menyala (Flashlight atau lampu Gun
## dengan durability > 0) dan sasaran berada dalam bulatan cahaya kecil
## keliling pemain di dunia server. Logik sama dengan disuluh_bulatan().
static func server_klien_dalam_bulatan(server: Object, klien: Dictionary,
		pos_sasaran: Vector2) -> bool:
	if server == null or typeof(klien) != TYPE_DICTIONARY:
		return false
	var kawasan := server_kawasan(server)
	if kawasan == null:
		return false
	if not _server_gelap_untuk_titik(kawasan, klien, pos_sasaran):
		return false
	if server_tangan_flashlight(klien) == "" and server_tangan_lampu_gun(klien) == "":
		return false
	return server_pos_pemain(klien).distance_to(pos_sasaran) <= server_jejari_bulatan(server)

## Benar bila klien membawa lampu yang menyala (Flashlight atau lampu Gun
## dengan durability > 0) dan konsol berada dalam bulatan cahaya kecil
## keliling pemain di dunia server. Logik sama dengan disuluh_bulatan().
static func server_konsol_dalam_bulatan(server: Object, id_klien: int,
		pos_sasaran: Vector2) -> bool:
	if server == null:
		return false
	var semua = server.get("_klien")
	if typeof(semua) != TYPE_DICTIONARY or not (semua as Dictionary).has(id_klien):
		return false
	var klien: Dictionary = (semua as Dictionary)[id_klien]
	return server_klien_dalam_bulatan(server, klien, pos_sasaran)


static func server_konsol_disekat_gelap(server: Object, id_klien: int,
		pos_sasaran: Vector2) -> bool:
	if server == null:
		return false
	var semua = server.get("_klien")
	if typeof(semua) != TYPE_DICTIONARY or not (semua as Dictionary).has(id_klien):
		return false
	var klien: Dictionary = (semua as Dictionary)[id_klien]
	if not server_ada_dalam_gelap(server, klien, pos_sasaran):
		return false
	if server_tembakan_boleh(server, id_klien, pos_sasaran, "left_hand") \
			or server_tembakan_boleh(server, id_klien, pos_sasaran, "right_hand"):
		return false
	if server_konsol_dalam_bulatan(server, id_klien, pos_sasaran):
		return false
	return true
