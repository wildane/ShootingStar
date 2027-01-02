class_name BahanBinaan
extends RefCounted

## Kos bina perabot TIDAK disimpan (bukan pada bangunan, bukan dalam save).
## Semasa Demolish, bahan diambil semula terus daripada scene preview bangunan
## (fail_mats_1..5 / kuantiti_1..5). Peta dibina dengan membaca SceneState
## (tanpa instantiate node), jadi tiada lonjakan FPS bila demolish.

const FOLDER_BINA := "res://scene/level_3/build_system"
const BIL_SLOT: int = 5

# Cache dibina sekali sahaja: laluan scene bangunan -> senarai bahan bina.
static var _peta_bahan: Dictionary = {}
static var _peta_item: Dictionary = {} # laluan item -> data (id/nama/ikon/scene_path)
static var _sedia: bool = false
## Fasa 3A: server/client MP set true bila unlock Storage Access aktif.
static var mp_storage_unlock: bool = false
# Cache senarai Storage zon sama: UI perabot memanggil bilangan_tersedia
# berpuluh kali semasa buka menu dan setiap 50 ms semasa menu terbuka, jadi
# carian grup + BFS zon_sama tidak perlu diulang selagi grid dan Storage sama.
static var _cache_zona: Dictionary = {}


# Senarai bahan bina untuk satu bangunan. Utamakan kos_bina() pada skrip
# bangunan sebenar (data ikut preview, tiada scan/save). Fallback ke peta
# preview untuk bangunan lama yang belum ada kos_bina().
static func bahan_binaan(bangunan: Node) -> Array:
	if not is_instance_valid(bangunan):
		return []
	if bangunan.has_method("kos_bina"):
		var kos = bangunan.kos_bina()
		if kos is Array:
			return kos
	var laluan := str(bangunan.scene_file_path)
	if laluan.is_empty():
		return []
	if not _sedia:
		_imbas_preview()
	return _peta_bahan.get(laluan, [])


# ==========================================================
# 🧺 SUMBER BAHAN: BEG PEMAIN + STORAGE DALAM ZON BINA SAMA
# ==========================================================
## Storage mesti berada pada zon bina (kumpulan lantai yang bersambung
## 4-jiran) yang sama dengan bangunan/stesen yang menggunakan bahan. Tiada
## had jarak: peti di hujung pangkalan tetap boleh dipakai asalkan lantainya
## bercantum dengan lantai stesen itu.
static func storan_zona_sama(sumber: Node, pos_rujukan: Vector2 = Vector2.INF, untuk_simpanan: bool = false) -> Array:
	var hasil: Array = []
	if not is_instance_valid(sumber) or not (sumber is Node2D):
		return hasil
	# Multiplayer: sebelum Storage Access unlock, Storage bukan sumber bahan.
	# Selepas unlock, satu research membuka akses untuk semua pemain dan semua
	# kawasan (tiada had zon bina), tetapi masih hanya untuk perabot skop.
	# Senarai simpanan Repair/Scrap (untuk_simpanan = true) kekal ikut zon.
	var mp_semua_kawasan: bool = false
	if not untuk_simpanan:
		var nm = sumber.get_node_or_null("/root/NetworkManager")
		if nm != null and (bool(nm.get("aktif")) or bool(nm.get("mod_server"))):
			if not mp_storage_unlock or not _mp_perabot_storage_dibenarkan(sumber):
				return hasil
			mp_semua_kawasan = true
	var pokok := sumber.get_tree()
	if pokok == null:
		return hasil
	var grid := pokok.get_first_node_in_group("BuildGrid")
	if grid == null or not grid.has_method("zon_sama"):
		return hasil
	var pos: Vector2 = pos_rujukan
	if pos == Vector2.INF:
		pos = (sumber as Node2D).global_position
	var calon: Array = []
	var sidik: String = ""
	var kumpulan: Array = ["Furniture", "Spaceship"] if untuk_simpanan else ["Furniture"]
	for grp in kumpulan:
		for nod in pokok.get_nodes_in_group(grp):
			if not is_instance_valid(nod) or nod == sumber or not (nod is Node2D):
				continue
			if untuk_simpanan:
				if typeof(nod.get("simpanan")) != TYPE_ARRAY:
					continue
			elif not nod.has_method("bilangan_storan") or not nod.has_method("ambil_storan"):
				continue
			if calon.has(nod):
				continue
			calon.append(nod)
			var np: Vector2 = (nod as Node2D).global_position
			sidik += "%d:%d:%d;" % [nod.get_instance_id(), roundi(np.x * 100.0), roundi(np.y * 100.0)]
	var versi_zon = grid.get("versi_zon")
	var mod_kunci: String = "u" if untuk_simpanan else ("m" if mp_semua_kawasan else "s")
	var kunci: String = "%s|%d|%d|%d|%d|%d|%s" % [mod_kunci,
		sumber.get_instance_id(), grid.get_instance_id(),
		int(versi_zon) if versi_zon != null else 0, roundi(pos.x * 100.0), roundi(pos.y * 100.0), sidik]
	if _cache_zona.has(kunci):
		return (_cache_zona[kunci] as Array).duplicate()
	if mp_semua_kawasan:
		hasil = calon.duplicate()
	elif grid.has_method("zon_komponen") and grid.has_method("sel_dunia"):
		var komponen: Dictionary = grid.zon_komponen(pos)
		for nod in calon:
			if komponen.has(grid.sel_dunia((nod as Node2D).global_position)):
				hasil.append(nod)
	else:
		for nod in calon:
			if grid.zon_sama(pos, (nod as Node2D).global_position):
				hasil.append(nod)
	if _cache_zona.size() >= 256:
		_cache_zona.clear()
	_cache_zona[kunci] = hasil.duplicate()
	return hasil


# Jumlah satu bahan yang boleh dipakai: beg pemain + Storage dalam zon bina
# yang sama. `pos_rujukan` membolehkan grid tile memakai sel sasaran, bukan
# posisi pemain yang mungkin berdiri di luar lantai.
static func bilangan_tersedia(sumber: Node, id_barang: String, pos_rujukan: Vector2 = Vector2.INF) -> int:
	if id_barang.is_empty() or not is_instance_valid(sumber):
		return 0
	var jumlah: int = 0
	var inv = sumber.get_node_or_null("/root/InventoryManager")
	if inv != null:
		jumlah += int(inv.bilangan_item(id_barang))
	for peti in storan_zona_sama(sumber, pos_rujukan):
		if is_instance_valid(peti):
			jumlah += int(peti.bilangan_storan(id_barang))
	return jumlah


# Adakah semua bahan dalam senarai cukup (beg + Storage dalam zon sama)?
# Setiap baris boleh guna kunci "diperlukan" atau "kuantiti".
static func cukup_bahan(sumber: Node, senarai: Array, pos_rujukan: Vector2 = Vector2.INF) -> bool:
	for data in senarai:
		if typeof(data) != TYPE_DICTIONARY:
			continue
		if bilangan_tersedia(sumber, str(data.get("id", "")), pos_rujukan) < _perlu(data):
			return false
	return true


# Tolak bahan: beg pemain dahulu, kemudian Storage dalam zon bina yang sama.
# Semua dah disemak sebelum apa-apa ditolak, jadi tiada tolakan separuh jalan.
static func tolak_bahan(sumber: Node, senarai: Array, pos_rujukan: Vector2 = Vector2.INF) -> bool:
	if not cukup_bahan(sumber, senarai, pos_rujukan):
		return false
	var inv = sumber.get_node_or_null("/root/InventoryManager") if is_instance_valid(sumber) else null
	for data in senarai:
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var id: String = str(data.get("id", ""))
		var baki: int = _perlu(data)
		if baki <= 0:
			continue
		if inv != null:
			var dari_beg: int = mini(int(inv.bilangan_item(id)), baki)
			if dari_beg > 0 and inv.tolak_item(id, dari_beg):
				baki -= dari_beg
		for peti in storan_zona_sama(sumber, pos_rujukan):
			if baki <= 0:
				break
			if is_instance_valid(peti):
				baki -= int(peti.ambil_storan(id, baki))
		if inv != null:
			inv.kemas_kini_selepas_batch()
	return true


## Skop Fasa 3A: hanya Smelter, Fabricator, Kitchen dan Upgrade Station.
static func _mp_perabot_storage_dibenarkan(sumber: Node) -> bool:
	if not is_instance_valid(sumber) or not (sumber is Node):
		return false
	if sumber.is_in_group("UpgradeStation") or sumber.is_in_group("Smelter") or sumber.is_in_group("Kitchen"):
		return true
	return str(sumber.get("nama_stesen")) in ["Smelter", "Fabricator", "Kitchen"]

static func _perlu(data: Dictionary) -> int:
	if data.has("diperlukan"):
		return int(data.get("diperlukan", 0))
	return int(data.get("kuantiti", 0))


# Popup terapung bagi setiap bahan. tanda = -1 semasa bahan ditolak (merah),
# +1 semasa bahan dipulangkan (hijau). Setiap bahan disusun bertingkat supaya
# popup tidak bertindih.
static func papar_iklan(bahan: Array, pos_dunia: Vector2, sumber: Node, tanda: int) -> void:
	var ofset: float = 0.0
	for data in bahan:
		var banyak: int = int(data.get("diperlukan", 0))
		if banyak <= 0:
			continue
		var ikon = data.get("ikon")
		var tekstur: Texture2D = ikon if ikon is Texture2D else null
		DropComponent.tunjuk_popup_bahan(
			tekstur, tanda * banyak, str(data.get("nama", "")), pos_dunia + Vector2(0.0, ofset), sumber
		)
		ofset -= 9.0


# Pulangkan semua bahan bina bangunan ini ke inventori, kemudian tunjuk popup
# "+N <nama>". Bangunan yang previewnya tiada hanya dibuang tanpa pulangan.
## Pulangkan senarai bahan (format sama seperti kos_bina) ke inventori pemain,
## bersama popup "+N". Dipakai bila kerja yang sudah dibayar dibatalkan, contoh
## hologram kapal yang dibatalkan sebelum dibina.
static func pulangkan_senarai(sumber: Node, senarai: Array, pos_dunia: Vector2 = Vector2.INF) -> void:
	if not is_instance_valid(sumber) or senarai.is_empty():
		return
	var inv = sumber.get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var pos: Vector2 = pos_dunia
	if pos == Vector2.INF and sumber is Node2D:
		pos = (sumber as Node2D).global_position
	var iklan: Array = []
	for data in senarai:
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var ikon = data.get("ikon")
		var tekstur: Texture2D = ikon if ikon is Texture2D else null
		if tekstur == null and ikon is String and ResourceLoader.exists(str(ikon)):
			tekstur = load(str(ikon))
		var banyak: int = _perlu(data)
		for _n in banyak:
			inv.tambah_item({
				"id": str(data.get("id", "")),
				"nama": str(data.get("nama", "")),
				"ikon": tekstur,
				"scene_path": str(data.get("scene_path", "")),
			}, true)
		var salinan: Dictionary = data.duplicate()
		salinan["ikon"] = tekstur
		salinan["diperlukan"] = banyak
		iklan.append(salinan)
	inv.kemas_kini_selepas_batch()
	papar_iklan(iklan, pos, sumber, 1)


static func pulangkan(bangunan: Node) -> void:
	var bahan := bahan_binaan(bangunan)
	if bahan.is_empty():
		return
	var inv = bangunan.get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	for data in bahan:
		var banyak: int = int(data.get("diperlukan", 0))
		for _n in banyak:
			inv.tambah_item({
				"id": str(data.get("id", "")),
				"nama": str(data.get("nama", "")),
				"ikon": data.get("ikon"),
				"scene_path": str(data.get("scene_path", "")),
			}, true)
	inv.kemas_kini_selepas_batch()
	papar_iklan(bahan, bangunan.global_position + Vector2(0.0, -10.0), bangunan, 1)


# Imbas scene preview di folder bina. Baca SceneState, jangan instantiate node,
# supaya tiada lonjakan FPS (instantiate preview + item boleh mahal).
static func _imbas_preview() -> void:
	_sedia = true
	for laluan in _semua_tscn(FOLDER_BINA):
		if not laluan.get_file().to_lower().contains("review"):
			continue
		var scene := load(laluan) as PackedScene
		if scene == null:
			continue
		var prop := _baca_prop_root(scene)
		var bangunan: String = str(prop.get("fail_bangunan_sebenar_tscn", ""))
		if bangunan.is_empty():
			continue
		_peta_bahan[bangunan] = _bahan_dari_prop(prop)


static func _bahan_dari_prop(prop: Dictionary) -> Array:
	var senarai: Array = []
	for i in range(1, BIL_SLOT + 1):
		var laluan: String = str(prop.get("fail_mats_%d" % i, ""))
		if laluan.is_empty():
			continue
		# Kuantiti lalai ialah 1 (sama seperti export default pada preview).
		# SceneState hanya simpan nilai yang ditulis dalam .tscn, jadi jika
		# kuantiti tidak ditetapkan, guna 1.
		var banyak: int = 1
		if prop.has("kuantiti_%d" % i):
			banyak = int(prop.get("kuantiti_%d" % i))
		elif not prop.has("fail_mats_%d" % i):
			banyak = 0
		if banyak <= 0:
			continue
		var item := _data_item(laluan)
		senarai.append({
			"id": str(item.get("id", "")),
			"nama": str(item.get("nama", laluan.get_file().get_basename().capitalize())),
			"ikon": item.get("ikon", null),
			"scene_path": laluan,
			"diperlukan": banyak,
		})
	return senarai


static func _data_item(laluan: String) -> Dictionary:
	if _peta_item.has(laluan):
		return _peta_item[laluan]
	var data := {
		"id": "",
		"nama": laluan.get_file().get_basename().capitalize(),
		"ikon": null,
	}
	var scene := load(laluan) as PackedScene
	if scene:
		# id_barang / nama_barang biasanya default skrip (tiada dalam SceneState),
		# jadi instantiate sekali sahaja per jenis item, cache, kemudian free.
		var item := scene.instantiate()
		if item:
			if "id_barang" in item:
				data["id"] = str(item.get("id_barang"))
			if "nama_barang" in item:
				data["nama"] = str(item.get("nama_barang"))
			if "ikon_barang" in item:
				data["ikon"] = item.get("ikon_barang")
			item.free()
	_peta_item[laluan] = data
	return data


# Baca semua property yang ditetapkan pada nod root scene (index 0) tanpa
# instantiate. Cukup untuk export var preview dan property item.
static func _baca_prop_root(scene: PackedScene) -> Dictionary:
	var hasil: Dictionary = {}
	var state := scene.get_state()
	if state == null or state.get_node_count() <= 0:
		return hasil
	for i in state.get_node_property_count(0):
		hasil[state.get_node_property_name(0, i)] = state.get_node_property_value(0, i)
	return hasil


static func _semua_tscn(folder: String) -> Array:
	var hasil: Array = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return hasil
	dir.list_dir_begin()
	var nama := dir.get_next()
	while nama != "":
		var laluan := folder.path_join(nama)
		if dir.current_is_dir():
			if not nama.begins_with("."):
				hasil.append_array(_semua_tscn(laluan))
		elif nama.to_lower().ends_with(".tscn"):
			hasil.append(laluan)
		nama = dir.get_next()
	dir.list_dir_end()
	return hasil
