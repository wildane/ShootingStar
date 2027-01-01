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
## "PenghalangBumbung", liputan penuh KawasanPenuh). Hanya mob luar (ID 0)
## memeriksa layer ini supaya tidak masuk ke bawah bumbung. Pemain dan mob
## dalam TheAquaHusk (ID 1) tidak memeriksanya.
const BIT_PENGHALANG_BUMBUNG: int = 1 << 10
const GRUP_PENGHALANG_BUMBUNG: String = "PenghalangBumbungAqua"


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
