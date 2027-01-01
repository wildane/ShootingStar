class_name LapisanKawasan
extends Node2D

## Komponen lapisan kawasan boleh guna semula.
## ID 0 = luar (angkasa, asteroid, Ant Island, bumbung TheAquaHusk).
## ID 1 = dalam TheAquaHusk (lantai bawah). Kawasan bertutup lain boleh guna
## ID 2, 3 dan seterusnya; setiap ID ada bit collision layer dinding dalam
## sendiri supaya pemain luar tidak tersekat dinding dalam kawasan.
## Nod ini menyimpan ID kawasan dan nombor collision layer kawasan.

@export var id_kawasan: int = 1
@export var layer_collision: int = 6

const ID_LUAR: int = 0
const ID_AQUA: int = 1
const GRUP_MOB_AQUA: String = "MobTheAquaHusk"
## Bit layer untuk ID kawasan 1..4. Layer 6 (32) ialah kawasan_dalam;
## layer 8 (128) sudah dipakai kumpulan mob, jadi ID 2..4 guna layer 7, 9, 10.
const BIT_KAWASAN: Array[int] = [32, 64, 256, 512]
## Layer 11 (bit 1024): penghalang bumbung TheAquaHusk (StaticBody2D
## "PenghalangBumbung", liputan penuh KawasanPenuh) dan penutup pejal mulut
## lorong bawah "PenutupPintuBawah". Hanya mob luar (ID 0) memeriksa layer
## ini supaya tidak masuk ke bawah bumbung atau ikut celah pintu bawah.
## Pemain (mask 154/186) tidak memeriksanya. PenutupPintuBawah juga berada
## pada layer 6 (bit 32) supaya pemain ID 1 dan mob dalam (ID 1) tidak boleh
## keluar melalui mulut pintu bawah. Pintu bawah ditutup sepenuhnya untuk
## masuk/keluar; jalan masuk dan keluar hanya ikut tangga bumbung.
const BIT_PENGHALANG_BUMBUNG: int = 1 << 10
const GRUP_PENGHALANG_BUMBUNG: String = "PenghalangBumbungAqua"
## Penutup pejal mulut lorong lama bawah (celah pintu bawah local x~230..304,
## y~888..928). StaticBody2D "PenutupPintuBawah" pada layer 6 + 11
## (bit 32 | 1024 = 1056): menutup pintu bawah untuk mob luar, pemain ID 1
## dan mob dalam; pemain ID 0 di bumbung (mask 154) masih melintas di atasnya.
const GRUP_PENUTUP_PINTU_BAWAH: String = "PenutupPintuBawahAqua"
const POSISI_PENUTUP_PINTU_BAWAH: Vector2 = Vector2(267.0, 902.0)
const SAIZ_PENUTUP_PINTU_BAWAH: Vector2 = Vector2(130.0, 56.0)
## Z sprite bumbung TheAquaHusk. Entiti luar/atas bumbung (ID 0) di dalam
## footprint mesti dilukis di atasnya (> 51); entiti dalam (ID 1) kekal < 50
## supaya tersorok di bawah bumbung bila pemain di luar.
const Z_BUMBUNG: int = 50
const Z_ATAS_BUMBUNG: int = 51
## Kumpulan nod dinamik yang z-nya dikemas kini oleh pengurus z TheAquaHusk
## (KegelapanAquaHusk._kemas_z_lapisan_dinamik). Daftar bila _ready.
const GRUP_ENTITI_Z: String = "EntitiZAquaHusk"
## Meta z asal sebelum diangkat ke atas bumbung.
const META_Z_ASAL: String = "z_lapisan_asal"
## Meta medan ID lapisan untuk entiti tanpa medan id_lapisan_kawasan.
const META_ID_LAPISAN: String = "id_lapisan_kawasan"


static func bit_untuk_id(id: int) -> int:
	if id <= 0:
		return 0
	var indeks: int = clampi(id - 1, 0, BIT_KAWASAN.size() - 1)
	return BIT_KAWASAN[indeks]


static func semua_bit_kawasan() -> int:
	var topeng: int = 0
	for b in BIT_KAWASAN:
		topeng |= b
	return topeng


static func id_dari_nod(nod: Node) -> int:
	if nod == null or not is_instance_valid(nod):
		return ID_LUAR
	if "id_lapisan_kawasan" in nod:
		return maxi(0, int(nod.get("id_lapisan_kawasan")))
	if nod.has_meta("id_lapisan_kawasan"):
		return maxi(0, int(nod.get_meta("id_lapisan_kawasan")))
	if nod.is_in_group(GRUP_MOB_AQUA):
		return ID_AQUA
	return ID_LUAR


static func id_pemain(pemain: Node) -> int:
	return id_dari_nod(pemain)


static func sama_lapisan(a: Node, b: Node) -> bool:
	return id_dari_nod(a) == id_dari_nod(b)


static func id_sama_dengan(nod: Node, id: int) -> bool:
	return id_dari_nod(nod) == id


## Tetapkan ID lapisan pada nod (pemain/mob jauh) dan kemas kini collision
## mask: bit layer kawasan lain dibuang, bit layer ID baharu ditambah.
static func tetapkan_id(nod: Node, id: int) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	var id_sah: int = maxi(0, id)
	if "id_lapisan_kawasan" in nod:
		nod.set("id_lapisan_kawasan", id_sah)
	else:
		nod.set_meta("id_lapisan_kawasan", id_sah)
	if nod is CollisionObject2D:
		var co := nod as CollisionObject2D
		var topeng: int = co.collision_mask & ~semua_bit_kawasan()
		var bit: int = bit_untuk_id(id_sah)
		if bit > 0:
			topeng |= bit
		co.collision_mask = topeng


static func reset_pemain(pemain: Node) -> void:
	tetapkan_id(pemain, ID_LUAR)


## Benar bila nod berada dalam pokok kawasan TheAquaHusk (induk ada kaedah
## dalam_kawasan atau kumpulan KegelapanAquaHusk).
static func dalam_kawasan_aqua(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	var n: Node = nod
	while n != null:
		if n.is_in_group("KegelapanAquaHusk") or n.has_method("dalam_kawasan"):
			return true
		n = n.get_parent()
	return false


## Benar bila mob tergolong dalam TheAquaHusk (ID 1): di bawah pokok kawasan
## atau dalam kumpulan MobTheAquaHusk.
static func mob_dalam_kawasan_aqua(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	if dalam_kawasan_aqua(nod) or nod.is_in_group(GRUP_MOB_AQUA):
		return true
	return id_dari_nod(nod) == ID_AQUA


## Mask mob: mob luar (ID 0) berlanggar penghalang bumbung; mob dalam
## TheAquaHusk (ID 1) tidak. Guna untuk mask asas dan mask tembus/bebas.
static func mask_mob_dengan_penghalang(nod: Node, mask: int) -> int:
	if mob_dalam_kawasan_aqua(nod):
		return mask & ~BIT_PENGHALANG_BUMBUNG
	return mask | BIT_PENGHALANG_BUMBUNG


## ID lapisan kawasan untuk entiti dinamik (pemain, peluru, dron, loot, kesan).
## Urutan sumber yang konsisten:
## 1. Medan/meta id_lapisan_kawasan (pemain, proksi MP, MP cermin, tag cipta).
## 2. Medan id_lapisan_penembak (lendir mob).
## 3. Kumpulan MobTheAquaHusk (mob/boss dalam TheAquaHusk).
## 4. Dron: ikut lapisan pemain sasaran (target_player).
## 5. Keturunan nod TheAquaHusk (kesan/partikel/item dicipta dalam kawasan).
## 6. Lalai ID 0 (luar/atas bumbung).
static func id_entiti_dinamik(nod: Node) -> int:
	if nod == null or not is_instance_valid(nod):
		return ID_LUAR
	if "id_lapisan_kawasan" in nod:
		return maxi(0, int(nod.get("id_lapisan_kawasan")))
	if nod.has_meta(META_ID_LAPISAN):
		return maxi(0, int(nod.get_meta(META_ID_LAPISAN)))
	if "id_lapisan_penembak" in nod:
		return maxi(0, int(nod.get("id_lapisan_penembak")))
	if nod.is_in_group(GRUP_MOB_AQUA):
		return ID_AQUA
	if "target_player" in nod:
		var tp = nod.get("target_player")
		if tp is Node and is_instance_valid(tp):
			return id_dari_nod(tp as Node)
	if dalam_kawasan_aqua(nod):
		return ID_AQUA
	return ID_LUAR


## ID lapisan bagi entiti yang dicipta oleh `pencipta` (item jatuh, beg,
## kesan, peluru): ikut lapisan pencipta, contoh pemain ID 0/1, mob dalam
## TheAquaHusk ID 1, konsol dalam TheAquaHusk ID 1, meteorit luar ID 0.
static func id_pencipta_entiti(pencipta: Node) -> int:
	if pencipta == null or not is_instance_valid(pencipta):
		return ID_LUAR
	return id_entiti_dinamik(pencipta)


## Z sasaran entiti. ID 0 dalam footprint bumbung diangkat ke atas bumbung
## (z >= 51) sambil mengekalkan susunan relatif asal: z asal 0/4 -> 51,
## pemain z 10 -> 51, cut-out z 12 -> 53. Z >= 50 dikekalkan. ID 1 atau di
## luar footprint kekal z asal (< 50 untuk kandungan dalam).
static func z_entiti(lap: int, z_asal: int, dalam_footprint: bool) -> int:
	if lap == ID_LUAR and dalam_footprint and z_asal < Z_BUMBUNG:
		return Z_ATAS_BUMBUNG + maxi(0, z_asal - 10)
	return z_asal


## Z asal entiti sebelum diangkat. Disimpan sekali dalam meta META_Z_ASAL.
static func z_asal_entiti(nod: CanvasItem) -> int:
	if not nod.has_meta(META_Z_ASAL):
		nod.set_meta(META_Z_ASAL, nod.z_index)
	return int(nod.get_meta(META_Z_ASAL))


## Tetapkan z entiti ikut lapisan dan sama ada posisinya dalam footprint
## bumbung TheAquaHusk. `lap < 0` bermaksud baca lapisan dari nod sendiri.
static func atur_z(nod: CanvasItem, dalam_footprint: bool, lap: int = -1) -> int:
	if nod == null or not is_instance_valid(nod):
		return 0
	var z_asal: int = z_asal_entiti(nod)
	if lap < 0:
		lap = id_entiti_dinamik(nod)
	var z_target: int = z_entiti(lap, z_asal, dalam_footprint)
	if nod.z_index != z_target:
		nod.z_index = z_target
	return z_target


## Cari nod TheAquaHusk yang footprint bumbungnya mengandungi posisi dunia.
static func aqua_di_posisi(pokok: SceneTree, pos: Vector2) -> Node:
	if pokok == null:
		return null
	for a in pokok.get_nodes_in_group("KegelapanAquaHusk"):
		if a is Node2D and a.has_method("di_atas_bumbung") \
				and bool(a.call("di_atas_bumbung", pos)):
			return a
	return null


## Kemas z entiti berdasarkan posisi duniainya sekarang (cari footprint aqua).
static func atur_z_pada_posisi(nod: Node2D) -> int:
	if nod == null or not is_instance_valid(nod):
		return 0
	var dalam_footprint: bool = false
	var pokok: SceneTree = nod.get_tree() if nod.is_inside_tree() else null
	if pokok != null:
		dalam_footprint = aqua_di_posisi(pokok, nod.global_position) != null
	return atur_z(nod, dalam_footprint)


## Daftar entiti dinamik dalam GRUP_ENTITI_Z dan tag lapisan pilihan. Panggil
## selepas nod masuk pokok (add_child).
static func daftar_entiti_z(nod: CanvasItem, lap: int = -1) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if lap >= 0 and not nod.has_meta(META_ID_LAPISAN):
		nod.set_meta(META_ID_LAPISAN, maxi(0, lap))
	if nod.is_inside_tree() and not nod.is_in_group(GRUP_ENTITI_Z):
		nod.add_to_group(GRUP_ENTITI_Z)


## ID lapisan kawasan klien di server; -1 bila tiada (ujian lama).
static func id_klien_server(server: Object, id_klien: int) -> int:
	if server == null:
		return -1
	var semua = server.get("_klien")
	if typeof(semua) != TYPE_DICTIONARY or not (semua as Dictionary).has(id_klien):
		return -1
	var klien = (semua as Dictionary)[id_klien]
	if typeof(klien) != TYPE_DICTIONARY or not (klien as Dictionary).has("id_lapisan_kawasan"):
		return -1
	return maxi(0, int((klien as Dictionary).get("id_lapisan_kawasan", 0)))


static func server_sama_lapisan(server: Object, id_klien: int, nod: Node) -> bool:
	var id: int = id_klien_server(server, id_klien)
	if id < 0:
		return true
	return id == id_dari_nod(nod)
