class_name JadualPerabot
extends RefCounted

## Jadual saiz perabot Shooting Star (1 sel = 16 px).
##
## Setiap perabot mempunyai footprint grid tetap. `px` ialah saiz footprint
## asas (rotasi 0). Putaran 90/270 menukar lebar dan tinggi footprint.
## `perlu_zon` = perabot mesti berada di atas lantai/zon bina.
## Semua nilai ini dipakai oleh preview, perabot siap, save dan multiplayer
## supaya peraturan SP/MP sama.

const SEL: float = 16.0
## Toleransi tepi sel: sentuhan tepi / overflow collider 1-2 px tidak dikira
## sebagai menduduki sel jiran.
const TOLERANSI_SEL: float = 2.0
const KUMPULAN_RANCANGAN: String = "RancanganPerabotDiletak"
const TRIGGER_TAMBAH_BIASA: Vector2 = Vector2(8.0, 8.0)
const TRIGGER_TAMBAH_LEBAR: Vector2 = Vector2(16.0, 16.0)
const KUNCI_TRIGGER_LEBAR: Array[String] = ["charging", "inverter", "solar"]

const DATA: Dictionary = {
	"smelter": {
		"nama": "Smelter",
		"actual": "res://scene/level_3/build_system/smelter/Smelter_Actual.tscn",
		"preview": "res://scene/level_3/build_system/smelter/Smelter_Preview.tscn",
		"px": Vector2(32.0, 32.0),
		"grid": Vector2i(2, 2),
		"orientasi": "horizontal",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_smelter_biru.png",
	},
	"fabricator": {
		"nama": "Fabricator",
		"actual": "res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn",
		"preview": "res://scene/level_3/build_system/fabricator/Fabricator_Preview.tscn",
		"px": Vector2(32.0, 32.0),
		"grid": Vector2i(2, 2),
		"orientasi": "horizontal",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_fabricator_biru.png",
	},
	"kitchen": {
		"nama": "Kitchen",
		"actual": "res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn",
		"preview": "res://scene/level_3/build_system/kitchen_table/KitchenTable_Preview.tscn",
		"px": Vector2(32.0, 32.0),
		"grid": Vector2i(2, 2),
		"orientasi": "horizontal",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_kitchen_biru.png",
	},
	"upgrade": {
		"nama": "Upgrade Station",
		"actual": "res://scene/level_3/build_system/upgrade_station/UpgradeStation_Actual.tscn",
		"preview": "res://scene/level_3/build_system/upgrade_station/UpgradeStation_Preview.tscn",
		"px": Vector2(32.0, 32.0),
		"grid": Vector2i(2, 2),
		"orientasi": "horizontal",
		"perlu_zon": true,
		"ikon": "res://scene/level_3/build_system/upgrade_station/upgrade_station_icon.svg",
	},
	"research": {
		"nama": "Research Table",
		"actual": "res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn",
		"preview": "res://scene/level_3/build_system/research_table/ResearchTable_Preview.tscn",
		"px": Vector2(32.0, 32.0),
		"grid": Vector2i(2, 2),
		"orientasi": "horizontal",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_research_biru.png",
	},
	"charging": {
		"nama": "Charging Station",
		"actual": "res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn",
		"preview": "res://scene/level_3/build_system/ChargingStation/ChargingStationPreview.tscn",
		"px": Vector2(16.0, 32.0),
		"grid": Vector2i(2, 1),
		"orientasi": "vertical",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_charging_biru.png",
	},
	"oxygen_diffuser": {
		"nama": "Oxygen Diffuser",
		"actual": "res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserActual.tscn",
		"preview": "res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserPreview.tscn",
		"px": Vector2(16.0, 32.0),
		"grid": Vector2i(2, 1),
		"orientasi": "vertical",
		"perlu_zon": true,
		"ikon": "res://scene/ui/oxygen.svg",
	},
	"inverter": {
		"nama": "Power Inverter",
		"actual": "res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn",
		"preview": "res://scene/level_3/build_system/PowerInverter/PowerInverterPreview.tscn",
		"px": Vector2(16.0, 32.0),
		"grid": Vector2i(2, 1),
		"orientasi": "vertical",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_inverter_biru.png",
	},
	"solar": {
		"nama": "Solar Panel",
		"actual": "res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn",
		"preview": "res://scene/level_3/build_system/SolarModule/SolarModulePreview.tscn",
		"px": Vector2(16.0, 32.0),
		"grid": Vector2i(2, 1),
		"orientasi": "vertical",
		"perlu_zon": false,
		"ikon": "res://scene/ui/ikon/perabot_solar_biru.png",
	},
	"storage": {
		"nama": "Storage",
		"actual": "res://scene/level_3/build_system/storage/Storage_Actual.tscn",
		"preview": "res://scene/level_3/build_system/storage/Storage_Preview.tscn",
		"px": Vector2(32.0, 32.0),
		"grid": Vector2i(2, 2),
		"orientasi": "kekal",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_storage_biru.png",
	},
	"bee_hive": {
		"nama": "Bee Hive",
		"actual": "res://scene/level_3/build_system/BeeHive/BeeHive_Actual.tscn",
		"preview": "res://scene/level_3/build_system/BeeHive/BeeHive_Preview.tscn",
		"px": Vector2(32.0, 32.0),
		"grid": Vector2i(2, 2),
		"orientasi": "kekal",
		"perlu_zon": true,
		"ikon": "res://scene/level_3/build_system/BeeHive/BeeHive.svg",
	},
	"turret": {
		"nama": "Turret",
		"actual": "res://scene/level_3/build_system/turret/TurretActual.tscn",
		"preview": "res://scene/level_3/build_system/turret/TurretPreview.tscn",
		"px": Vector2(16.0, 16.0),
		"grid": Vector2i(1, 1),
		"orientasi": "kekal",
		"perlu_zon": true,
		"ikon": "res://scene/ui/ikon/perabot_turret_biru.png",
	},
	"factory": {
		"nama": "Space Factory",
		"actual": "res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn",
		"preview": "res://scene/level_3/build_system/SpaceFactory/SpaceFactoryPreview.tscn",
		"px": Vector2(128.0, 128.0),
		"grid": Vector2i(8, 8),
		"orientasi": "kekal",
		"perlu_zon": false,
		"ikon": "res://scene/ui/ikon/perabot_factory_biru.png",
	},
}

const _KATA_KUNCI: Dictionary = {
	"smelter": "smelter",
	"fabricator": "fabricator",
	"kitchen": "kitchen",
	"upgradestation": "upgrade",
	"upgrade_station": "upgrade",
	"researchtable": "research",
	"research_table": "research",
	"chargingstation": "charging",
	"charging_station": "charging",
	"oxygen_diffuser": "oxygen_diffuser",
	"oxygendiffuser": "oxygen_diffuser",
	"powerinverter": "inverter",
	"power_inverter": "inverter",
	"solarmodule": "solar",
	"solar": "solar",
	"storage": "storage",
	"turret": "turret",
	"spacefactory": "factory",
	"space_factory": "factory",
	"beehive": "bee_hive",
	"bee_hive": "bee_hive",
}

## Perabot neutral bukan perabot pemain: jangan ikut grid, trigger atau rotate.
static func ialah_neutral(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	if nod.is_in_group("PerabotNeutral"):
		return true
	var skrip = nod.get_script()
	if skrip is Script:
		var laluan_skrip := str((skrip as Script).resource_path)
		if laluan_skrip.contains("/neutral/") or laluan_skrip.get_file().ends_with("_neutral.gd"):
			return true
	return false

static func kunci_daripada_laluan(laluan: String) -> String:
	if laluan.is_empty():
		return ""
	for kunci in DATA.keys():
		var data: Dictionary = DATA[kunci]
		if str(data["actual"]) == laluan or str(data["preview"]) == laluan:
			return str(kunci)
	var fail := laluan.get_file().to_lower()
	for perkataan in _KATA_KUNCI.keys():
		if fail.contains(str(perkataan)):
			return str(_KATA_KUNCI[perkataan])
	return ""

static func kunci_daripada_nod(nod: Node) -> String:
	if nod == null or not is_instance_valid(nod) or ialah_neutral(nod):
		return ""
	if nod.has_meta("perabot_kunci"):
		return str(nod.get_meta("perabot_kunci"))
	if not str(nod.scene_file_path).is_empty():
		var k := kunci_daripada_laluan(str(nod.scene_file_path))
		if not k.is_empty():
			return k
	if "fail_bangunan_sebenar_tscn" in nod:
		var laluan := str(nod.get("fail_bangunan_sebenar_tscn"))
		var k2 := kunci_daripada_laluan(laluan)
		if not k2.is_empty():
			return k2
	return ""

## Kunci hanya untuk perabot siap (bukan preview/rancangan).
static func kunci_actual_daripada_nod(nod: Node) -> String:
	if nod == null or not is_instance_valid(nod) or ialah_neutral(nod):
		return ""
	if nod.has_meta("perabot_preview") or nod.is_in_group(KUMPULAN_RANCANGAN):
		return ""
	var k := kunci_daripada_nod(nod)
	if k.is_empty() or not DATA.has(k):
		return ""
	var laluan := str(nod.scene_file_path)
	var data_k: Dictionary = DATA[k]
	if not laluan.is_empty():
		if laluan == str(data_k["actual"]):
			return k
		if laluan == str(data_k["preview"]):
			return ""
	if nod.has_meta("perabot_actual"):
		return str(nod.get_meta("perabot_kunci"))
	if nod.is_in_group("Furniture") or nod.has_method("kos_bina"):
		return k
	return ""

static func data(kunci: String) -> Dictionary:
	return DATA.get(kunci, {})

static func sah(kunci: String) -> bool:
	return DATA.has(kunci)

static func saiz_asas(kunci: String) -> Vector2:
	return (DATA[kunci]["px"] as Vector2) if DATA.has(kunci) else Vector2.ZERO

## Area trigger lebih besar daripada body: +4px setiap sisi (biasa),
## +8px setiap sisi untuk Charging/Solar/Inverter. Space Factory kekal.
static func saiz_trigger(kunci: String) -> Vector2:
	var saiz := saiz_asas(kunci)
	if saiz == Vector2.ZERO or kunci == "factory":
		return saiz
	if KUNCI_TRIGGER_LEBAR.has(kunci):
		return saiz + TRIGGER_TAMBAH_LEBAR
	return saiz + TRIGGER_TAMBAH_BIASA

static func rotasi_normal(rotasi: int) -> int:
	var r: int = rotasi % 360
	if r < 0:
		r += 360
	return int(round(float(r) / 90.0)) * 90 % 360

static func saiz_dunia(kunci: String, rotasi: int) -> Vector2:
	var s := saiz_asas(kunci)
	if rotasi_normal(rotasi) % 180 == 90:
		return Vector2(s.y, s.x)
	return s

static func rotasi_nod(nod: Node) -> int:
	if nod.has_meta("rotasi"):
		return rotasi_normal(int(nod.get_meta("rotasi")))
	if nod is Node2D:
		return rotasi_normal(int(round(rad_to_deg((nod as Node2D).rotation))))
	return 0

static func rotasi_preview(nod: Node) -> int:
	if nod == null:
		return 0
	if nod.has_meta("rotasi"):
		return rotasi_normal(int(nod.get_meta("rotasi")))
	if nod is Node2D:
		return rotasi_normal(int(round(rad_to_deg((nod as Node2D).rotation))))
	return 0

## Posisi tengah footprint yang sejajar grid 16 px.
static func posisi_snap(pos: Vector2, saiz_px: Vector2) -> Vector2:
	if saiz_px.x <= 0.0 or saiz_px.y <= 0.0:
		return pos
	var kiri_atas := ((pos - saiz_px * 0.5) / SEL).floor() * SEL
	return kiri_atas + saiz_px * 0.5

static func letak_preview(p: Node2D, pos: Vector2) -> Vector2:
	var kunci := kunci_daripada_nod(p)
	if kunci.is_empty():
		return pos
	var disnap := posisi_snap(pos, saiz_dunia(kunci, rotasi_preview(p)))
	p.global_position = disnap
	return disnap

## Semak dan tetapkan bentuk asas preview/perabot: sprite muat dalam footprint.
## Body = footprint grid; Area2D siap = trigger lebih besar (offset 0).
## Preview guna footprint body untuk semakan snap/pertindihan.
static func pasang_bentuk(nod: Node2D, kunci: String, guna_trigger: bool = true) -> void:
	if nod == null or not is_instance_valid(nod) or not nod.is_inside_tree() or not sah(kunci) or ialah_neutral(nod):
		return
	nod.set_meta("perabot_kunci", kunci)
	var px := saiz_asas(kunci)
	var trigger_px := saiz_trigger(kunci) if guna_trigger else px
	var sprite = nod.get("sprite")
	if not (sprite is Sprite2D):
		sprite = nod.get_node_or_null("Sprite2D")
	if sprite is Sprite2D and (sprite as Sprite2D).texture != null:
		var tex: Vector2 = (sprite as Sprite2D).texture.get_size()
		if tex.x > 0.0 and tex.y > 0.0:
			var skala: float = minf(px.x / tex.x, px.y / tex.y)
			(sprite as Sprite2D).scale = Vector2(skala, skala)
		(sprite as Sprite2D).position = Vector2.ZERO
	if kunci == "factory":
		return
	for anak in nod.get_children():
		if anak is CollisionShape2D:
			_tetapkan_kolider(anak as CollisionShape2D, px)
		elif anak is Area2D:
			var kawasan := anak as Area2D
			kawasan.position = Vector2.ZERO
			kawasan.rotation = 0.0
			if guna_trigger:
				# Trigger tidak menghalang dan tidak dikira untuk snap/pertindihan.
				kawasan.set_meta("kawasan_trigger", true)
				kawasan.collision_layer = 0
			for cucu in kawasan.get_children():
				if cucu is CollisionShape2D:
					_tetapkan_kolider(cucu as CollisionShape2D, trigger_px)

static func _tetapkan_kolider(kol: CollisionShape2D, px: Vector2) -> void:
	kol.position = Vector2.ZERO
	if kol.shape is RectangleShape2D:
		(kol.shape as RectangleShape2D).size = px

## Pasang bentuk + orientasi untuk perabot siap.
static func sedia_actual(nod: Node2D) -> void:
	var kunci := kunci_actual_daripada_nod(nod)
	if kunci.is_empty():
		return
	nod.set_meta("perabot_actual", true)
	pasang_bentuk(nod, kunci, true)
	if not nod.has_meta("rotasi"):
		nod.set_meta("rotasi", rotasi_normal(int(round(rad_to_deg(nod.rotation)))))

## Pasang bentuk grid/trigger pada perabot pemilik yang memiliki menu ini.
## Neutral dan preview diabaikan. Tiada UI ditambah.
static func pasang_pada_pemilik(menu: Node) -> void:
	if menu == null or not is_instance_valid(menu):
		return
	var nod: Node = menu
	while nod != null:
		if nod is Node2D and not kunci_actual_daripada_nod(nod).is_empty():
			sedia_actual(nod as Node2D)
			return
		nod = nod.get_parent()

static func sedia_preview(p: Node2D) -> void:
	var kunci := kunci_daripada_nod(p)
	if kunci.is_empty():
		return
	p.set_meta("perabot_preview", true)
	if not p.has_meta("rotasi"):
		p.set_meta("rotasi", 0)
	# Preview lama yang mewarisi scene: pastikan bukan kunci actual.
	pasang_bentuk(p, kunci, false)
	# Jangan set perabot_actual pada preview.
	if p.has_meta("perabot_actual"):
		p.remove_meta("perabot_actual")
	guna_putaran(p, rotasi_preview(p))
	snap_preview(p)

## Tapak dunia body preview (4 sudut selepas rotasi). Tidak guna trigger.
static func tapak_preview(p: Node2D) -> Rect2:
	if p == null or not is_instance_valid(p):
		return Rect2()
	var kunci := kunci_daripada_nod(p)
	if kunci.is_empty():
		return Rect2()
	var saiz := saiz_dunia(kunci, rotasi_preview(p))
	if saiz.x <= 0.0 or saiz.y <= 0.0:
		return Rect2()
	return Rect2(p.global_position - saiz * 0.5, saiz)

## Zon bina (layer lantai) untuk tapak body preview.
static func dalam_zon_bina_preview(p: Node2D) -> bool:
	var tapak := tapak_preview(p)
	if not tapak.has_area():
		return false
	return rect_dalam_zon(p.get_world_2d(), tapak, p)

## Zon larangan bina (contoh Space Factory) untuk tapak body preview.
static func kena_zon_larang_preview(p: Node2D) -> bool:
	var tapak := tapak_preview(p)
	if not tapak.has_area():
		return false
	return ZonBinaan.rect_kena_zon(p.get_world_2d(), tapak)

## Senarai sel grid 16px yang benar-benar diliputi body. Sel hanya dikira
## diduduki bila body menembusi bahagian dalam sel melebihi TOLERANSI_SEL;
## sentuhan tepi dan overflow kecil 1-2 px diabaikan.
static func sel_diliputi_body(tapak: Rect2, toleransi: float = TOLERANSI_SEL) -> Array[Vector2i]:
	var hasil: Array[Vector2i] = []
	if tapak.size.x <= 0.0 or tapak.size.y <= 0.0:
		return hasil
	var x0: int = floori(tapak.position.x / SEL) - 1
	var x1: int = floori(tapak.end.x / SEL) + 1
	var y0: int = floori(tapak.position.y / SEL) - 1
	var y1: int = floori(tapak.end.y / SEL) + 1
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			var sel := Rect2(float(x) * SEL, float(y) * SEL, SEL, SEL)
			var dalam := sel.grow(-toleransi)
			var kiri: float = maxf(tapak.position.x, dalam.position.x)
			var kanan: float = minf(tapak.end.x, dalam.end.x)
			var atas: float = maxf(tapak.position.y, dalam.position.y)
			var bawah: float = minf(tapak.end.y, dalam.end.y)
			if kanan - kiri > 0.05 and bawah - atas > 0.05:
				hasil.append(Vector2i(x, y))
	return hasil

## Dua tapak bertindih jika ada sel grid yang sama-sama diduduki body.
static func tapak_bertindih_sel(tapak_a: Rect2, tapak_b: Rect2,
		toleransi: float = TOLERANSI_SEL) -> bool:
	var sel_a := sel_diliputi_body(tapak_a, toleransi)
	if sel_a.is_empty():
		return false
	var set_b: Dictionary = {}
	for s in sel_diliputi_body(tapak_b, toleransi):
		set_b[s] = true
	for s in sel_a:
		if set_b.has(s):
			return true
	return false

## Tapak dunia setiap bentuk collider milik badan fizik (bukan trigger Area2D).
static func tapak_kolider_body(kol: Node) -> Array[Rect2]:
	var hasil: Array[Rect2] = []
	if kol == null or not is_instance_valid(kol):
		return hasil
	_kumpul_tapak_kolider_body(kol, hasil)
	return hasil

static func _kumpul_tapak_kolider_body(nod: Node, hasil: Array[Rect2]) -> void:
	for anak in nod.get_children():
		if anak is CollisionShape2D:
			var cs := anak as CollisionShape2D
			if cs.disabled or cs.shape == null:
				continue
			var kotak: Rect2 = cs.shape.get_rect()
			if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
				continue
			hasil.append(_aabb_daripada_transform(kotak, cs.global_transform))
		elif anak is CollisionObject2D:
			# Jangan ambil bentuk Area2D trigger di bawah badan yang sama.
			continue
		else:
			_kumpul_tapak_kolider_body(anak, hasil)

static func _rect_daripada_sel(sel_senarai: Array[Vector2i]) -> Rect2:
	if sel_senarai.is_empty():
		return Rect2()
	var min_x: int = sel_senarai[0].x
	var max_x: int = sel_senarai[0].x
	var min_y: int = sel_senarai[0].y
	var max_y: int = sel_senarai[0].y
	for s in sel_senarai:
		min_x = mini(min_x, s.x)
		max_x = maxi(max_x, s.x)
		min_y = mini(min_y, s.y)
		max_y = maxi(max_y, s.y)
	return Rect2(float(min_x) * SEL, float(min_y) * SEL,
		float(max_x - min_x + 1) * SEL, float(max_y - min_y + 1) * SEL)

## Perabot yang tidak boleh berdiri di atas cell lantai (Solar Panel).
static func _perlu_tolak_lantai(p: Node) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	if kunci_daripada_nod(p) == "solar":
		return true
	var skrip = p.get_script()
	if skrip is Script:
		var laluan := str((skrip as Script).resource_path)
		if laluan.ends_with("SolarModule.gd"):
			return true
	return p.has_method("_semak_sambungan_kuasa")

## Halangan placement: occupancy sel grid 16px.
## Hanya sel body yang diduduki dinding/pintu (siap atau rancangan) atau badan
## perabot lain yang menolak. Trigger, lantai, tepi collider dan overflow
## visual kecil tidak dikira. Preview di-snap dahulu sebelum semakan.
static func ada_halangan_letak(p: Node2D, tapak: Rect2 = Rect2()) -> bool:
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return false
	snap_preview(p)
	var kawasan_tapak := tapak_preview(p)
	if not kawasan_tapak.has_area():
		kawasan_tapak = tapak
	if not kawasan_tapak.has_area():
		return false
	var sel_preview := sel_diliputi_body(kawasan_tapak)
	if sel_preview.is_empty():
		return false
	var set_sel: Dictionary = {}
	for s in sel_preview:
		set_sel[s] = true
	# Solar Panel tidak boleh dibina di atas cell lantai; perabot lain kekal
	# boleh guna lantai (zon bina) seperti sedia ada.
	var tolak_lantai: bool = _perlu_tolak_lantai(p)

	# 1) Dinding/pintu/lantai BuildGrid: tile siap atau rancangan (pintu dekat
	# pemain boleh hilang collider sementara, jadi grid simpanan ini penting).
	for grid in p.get_tree().get_nodes_in_group("BuildGrid"):
		if grid == null or not is_instance_valid(grid):
			continue
		if grid.has_method("ada_dinding_di_sel"):
			for s in sel_preview:
				if bool(grid.call("ada_dinding_di_sel", s)):
					return true
		else:
			var jtile = grid.get("_tile") if "_tile" in grid else null
			var jrancang = grid.get("_rancang") if "_rancang" in grid else null
			for s in sel_preview:
				var j: int = int((jtile as Dictionary).get(s, -1)) if typeof(jtile) == TYPE_DICTIONARY else -1
				var r: int = int((jrancang as Dictionary).get(s, -1)) if typeof(jrancang) == TYPE_DICTIONARY else -1
				if j == 1 or j == 2 or r == 1 or r == 2:
					return true
		if tolak_lantai:
			if grid.has_method("ada_lantai_di_sel"):
				for s in sel_preview:
					if bool(grid.call("ada_lantai_di_sel", s)):
						return true
			elif "_tile" in grid:
				var jtile2 = grid.get("_tile")
				var jrancang2 = grid.get("_rancang")
				var lantai_bawah = grid.get("_lantai_bawah") if "_lantai_bawah" in grid else null
				for s in sel_preview:
					var j2: int = int((jtile2 as Dictionary).get(s, -1)) if typeof(jtile2) == TYPE_DICTIONARY else -1
					var r2: int = int((jrancang2 as Dictionary).get(s, -1)) if typeof(jrancang2) == TYPE_DICTIONARY else -1
					var lantai: bool = typeof(lantai_bawah) == TYPE_DICTIONARY and (lantai_bawah as Dictionary).has(s)
					if j2 == 0 or r2 == 0 or lantai:
						return true

	# 2) Badan fizik (wall/perabot lama/neutral) di sekitar sel body.
	var dunia := p.get_world_2d()
	if dunia == null:
		return false
	var ruang := dunia.direct_space_state
	if ruang == null:
		return false
	var query_rect := _rect_daripada_sel(sel_preview)
	var bentuk := RectangleShape2D.new()
	bentuk.size = query_rect.size
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = bentuk
	params.transform = Transform2D(0.0, query_rect.get_center())
	params.collision_mask = 1 | 2 | 8
	params.collide_with_bodies = true
	params.collide_with_areas = true
	var kecuali: Array[RID] = []
	if p is CollisionObject2D:
		kecuali.append((p as CollisionObject2D).get_rid())
	_kumpul_rid(p, kecuali)
	params.exclude = kecuali
	for hasil in ruang.intersect_shape(params, 256):
		var kol = hasil.get("collider")
		if kol == null or not is_instance_valid(kol) or not (kol is Node):
			continue
		var nod_kol := kol as Node
		if nod_kol == p or p.is_ancestor_of(nod_kol):
			continue
		if nod_kol is CharacterBody2D or nod_kol is Area2D:
			# Pemain/trigger bukan body pejal perabot.
			continue
		if nod_kol.is_in_group("Player") or (nod_kol.get_parent() != null and nod_kol.get_parent().is_in_group("Player")):
			continue
		if nod_kol.is_in_group(KUMPULAN_RANCANGAN):
			continue
		if not (nod_kol is CollisionObject2D):
			continue
		for t in tapak_kolider_body(nod_kol):
			for s in sel_diliputi_body(t):
				if set_sel.has(s):
					return true
	return false

static func snap_preview(p: Node2D) -> void:
	if p == null or not is_instance_valid(p):
		return
	var kunci := kunci_daripada_nod(p)
	if kunci.is_empty():
		return
	p.global_position = posisi_snap(p.global_position, saiz_dunia(kunci, rotasi_preview(p)))

## Putar preview 90° ikut jam, kekalkan sel kiri atas grid.
static func putar_preview(p: Node2D) -> int:
	var kunci := kunci_daripada_nod(p)
	if kunci.is_empty():
		return 0
	var lama := rotasi_preview(p)
	var baru := rotasi_normal(lama + 90)
	var saiz_lama := saiz_dunia(kunci, lama)
	var saiz_baru := saiz_dunia(kunci, baru)
	var kiri_atas := p.global_position - saiz_lama * 0.5
	guna_putaran(p, baru)
	p.global_position = kiri_atas + saiz_baru * 0.5
	if p.has_method("imbas_menggunakan_skala_inspector"):
		p.call("imbas_menggunakan_skala_inspector")
	return baru

static func guna_putaran(nod: Node2D, rotasi: int) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	var r := rotasi_normal(rotasi)
	nod.set_meta("rotasi", r)
	nod.rotation = deg_to_rad(float(r))

static func info_preview(p: Node) -> Dictionary:
	var kunci := kunci_daripada_nod(p)
	if kunci.is_empty():
		return {"nama": "Furniture", "ikon": null, "kunci": ""}
	var data := data(kunci)
	var nama := str(data.get("nama", "Furniture"))
	if p != null and "nama_bangunan" in p:
		var n := str(p.get("nama_bangunan")).strip_edges()
		if not n.is_empty():
			nama = n
	var ikon: Texture2D = null
	var laluan := str(data.get("ikon", ""))
	if not laluan.is_empty() and ResourceLoader.exists(laluan):
		var t = load(laluan)
		if t is Texture2D:
			ikon = t
	return {"nama": nama, "ikon": ikon, "kunci": kunci}

# ==========================================================
# PUTARAN PERABOT SIAP
# ==========================================================
static func sedang_proses(nod: Node) -> bool:
	if nod.has_method("sedang_proses"):
		if bool(nod.call("sedang_proses")):
			return true
	for prop in ["sedang_lebur", "_sedang_bina", "_sedang_buat", "_membina", "_hologram_aktif"]:
		if prop in nod and bool(nod.get(prop)):
			return true
	return false

## Semak sama ada perabot boleh diputar. Pulangkan {boleh, sebab, posisi, rot}.
static func semak_putaran(nod: Node2D, rot_baru: int) -> Dictionary:
	var kunci := kunci_actual_daripada_nod(nod)
	if kunci.is_empty():
		return {"boleh": false, "sebab": "Can't rotate this object.", "posisi": nod.global_position, "rot": 0}
	rot_baru = rotasi_normal(rot_baru)
	if sedang_proses(nod):
		return {"boleh": false, "sebab": "Can't rotate while it is processing.", "posisi": nod.global_position, "rot": nod_rot(nod)}
	var lama := rotasi_nod(nod)
	var saiz_lama := saiz_dunia(kunci, lama)
	var saiz_baru := saiz_dunia(kunci, rot_baru)
	var kiri_atas := nod.global_position - saiz_lama * 0.5
	var pos_baru := kiri_atas + saiz_baru * 0.5
	var rect := Rect2(kiri_atas, saiz_baru)
	var dunia := nod.get_world_2d()
	var d: Dictionary = data(kunci)
	if ZonBinaan.rect_kena_zon(dunia, rect):
		return {"boleh": false, "sebab": "Can't rotate: restricted area.", "posisi": pos_baru, "rot": rot_baru}
	if bool(d.get("perlu_zon", true)) and not rect_dalam_zon(dunia, rect, nod):
		return {"boleh": false, "sebab": "Can't rotate: outside build area.", "posisi": pos_baru, "rot": rot_baru}
	if ada_halangan(nod, dunia, rect):
		return {"boleh": false, "sebab": "Can't rotate: not enough room.", "posisi": pos_baru, "rot": rot_baru}
	if bertindih_rancangan(nod, rect):
		return {"boleh": false, "sebab": "Can't rotate: not enough room.", "posisi": pos_baru, "rot": rot_baru}
	return {"boleh": true, "sebab": "", "posisi": pos_baru, "rot": rot_baru}

static func nod_rot(nod: Node) -> int:
	return rotasi_nod(nod)

static func rect_dalam_zon(dunia: World2D, tapak: Rect2, kecuali: Node = null) -> bool:
	if dunia == null:
		return false
	var ruang := dunia.direct_space_state
	if ruang == null:
		return false
	var params := PhysicsPointQueryParameters2D.new()
	params.collide_with_areas = true
	params.collide_with_bodies = false
	params.collision_mask = 4
	if kecuali is CollisionObject2D:
		params.exclude = [(kecuali as CollisionObject2D).get_rid()]
	var tapak_dalam := tapak.grow(-1.0)
	if tapak_dalam.size.x <= 0.0 or tapak_dalam.size.y <= 0.0:
		return false
	var lajur: int = clampi(ceili(tapak_dalam.size.x / 4.0) + 1, 2, 10)
	var baris: int = clampi(ceili(tapak_dalam.size.y / 4.0) + 1, 2, 10)
	for i in range(lajur):
		for j in range(baris):
			var t := Vector2(float(i) / float(lajur - 1), float(j) / float(baris - 1))
			params.position = tapak_dalam.position + tapak_dalam.size * t
			var ada := false
			for hasil in ruang.intersect_point(params, 8):
				var kawasan := hasil.get("collider") as Node
				if kawasan != null and kawasan.get_collision_layer_value(3):
					ada = true
					break
			if not ada:
				return false
	return true

static func ada_halangan(nod: Node2D, dunia: World2D, tapak: Rect2) -> bool:
	if dunia == null:
		return false
	var ruang := dunia.direct_space_state
	if ruang == null:
		return false
	var bentuk := RectangleShape2D.new()
	bentuk.size = Vector2(maxf(1.0, tapak.size.x), maxf(1.0, tapak.size.y))
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = bentuk
	params.transform = Transform2D(0.0, tapak.get_center())
	params.collision_mask = 1 | 2 | 8
	params.collide_with_bodies = true
	params.collide_with_areas = true
	var kecuali: Array[RID] = []
	if nod is CollisionObject2D:
		kecuali.append((nod as CollisionObject2D).get_rid())
	_kumpul_rid(nod, kecuali)
	params.exclude = kecuali
	for hasil in ruang.intersect_shape(params, 16):
		var kol = hasil.get("collider")
		if kol == null or not is_instance_valid(kol):
			continue
		if not (kol is Node):
			continue
		if kol == nod or nod.is_ancestor_of(kol):
			continue
		if kol is Area2D and (kol as Area2D).has_meta("kawasan_trigger"):
			continue
		var n: Node = kol
		if n.is_in_group("Player") or (n.get_parent() != null and n.get_parent().is_in_group("Player")):
			continue
		return true
	return false

static func _kumpul_rid(nod: Node, senarai: Array[RID]) -> void:
	for anak in nod.get_children():
		if anak is CollisionObject2D:
			senarai.append((anak as CollisionObject2D).get_rid())
		_kumpul_rid(anak, senarai)

static func bertindih_rancangan(nod: Node, tapak: Rect2) -> bool:
	if not nod.is_inside_tree():
		return false
	for lain in nod.get_tree().get_nodes_in_group(KUMPULAN_RANCANGAN):
		if lain == nod or not is_instance_valid(lain) or lain.is_queued_for_deletion():
			continue
		var t := _tapak_nod(lain)
		if t.size.x <= 0.0 or t.size.y <= 0.0:
			continue
		if tapak.intersects(t):
			return true
	return false

static func _tapak_nod(nod: Node) -> Rect2:
	var kunci := kunci_daripada_nod(nod)
	if not kunci.is_empty() and nod is Node2D:
		var n2 := nod as Node2D
		var saiz := saiz_dunia(kunci, rotasi_preview(nod))
		if saiz.x > 0.0 and saiz.y > 0.0:
			return Rect2(n2.global_position - saiz * 0.5, saiz)
	var area = nod.get("area_penderia")
	if not (area is Area2D) or not is_instance_valid(area):
		return Rect2()
	var hasil := Rect2()
	var ada := false
	for anak in _semua_kolider(area):
		if not (anak is CollisionShape2D) or anak.shape == null:
			continue
		var bentuk := anak as CollisionShape2D
		var setempat: Rect2 = bentuk.shape.get_rect()
		var kotak := _aabb_daripada_transform(setempat, bentuk.global_transform)
		hasil = kotak if not ada else hasil.merge(kotak)
		ada = true
	return hasil

static func _semua_kolider(nod: Node) -> Array:
	var senarai: Array = []
	for anak in nod.get_children():
		if anak is CollisionShape2D:
			senarai.append(anak)
		else:
			senarai.append_array(_semua_kolider(anak))
	return senarai

static func _aabb_daripada_transform(kotak: Rect2, xf: Transform2D) -> Rect2:
	var sudut := [
		xf * kotak.position,
		xf * Vector2(kotak.end.x, kotak.position.y),
		xf * kotak.end,
		xf * Vector2(kotak.position.x, kotak.end.y),
	]
	var min_v: Vector2 = sudut[0]
	var maks_v: Vector2 = sudut[0]
	for t in sudut:
		min_v = min_v.min(t)
		maks_v = maks_v.max(t)
	return Rect2(min_v, maks_v - min_v)
