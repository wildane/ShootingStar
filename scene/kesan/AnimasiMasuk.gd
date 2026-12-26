extends RefCounted

## Animasi masuk lembut untuk mob, meteorit, hiasan dan benda boleh harvest.
## Semua jenis guna satu skrip ini + KesanMasuk.gd (tiada aset baharu).
## - SP: animasi + bunyi lembut dimainkan terus.
## - MP: server set masa kunci sahaja (tiada visual/bunyi); klien mainkan
##   animasi yang sama untuk setiap objek yang di-spawn melalui snapshot sedia ada.
## - Tidak mengubah collision, HP, AI, harvest atau kuantiti spawn.

const KESAN_NOD := preload("res://scene/kesan/KesanMasuk.gd")

const JENIS_MOB_TANAH := "mob_tanah"
const JENIS_MOB_TERBANG := "mob_terbang"
const JENIS_IKAN := "ikan"
const JENIS_SEMUT := "semut"
const JENIS_METEORIT := "meteorit"
const JENIS_MAYAT := "mayat"
const JENIS_TUAI := "tuai"

## Tempoh animasi (saat): 0.3 - 0.8 mengikut jenis.
const TEMPOH: Dictionary = {
	"mob_tanah": 0.5,
	"mob_terbang": 0.4,
	"ikan": 0.45,
	"semut": 0.35,
	"meteorit": 0.52,
	"mayat": 0.32,
	"tuai": 0.32,
}

## Bunyi lembut badan/jenis (dijana dalam Sfx, tiada fail media).
const BUNYI: Dictionary = {
	"mob_tanah": "masuk_tanah",
	"mob_terbang": "masuk_terbang",
	"ikan": "masuk_ikan",
	"semut": "masuk_semut",
	"meteorit": "masuk_meteor",
	"mayat": "masuk_tuai",
	"tuai": "masuk_tuai",
}

## Isipadu rendah supaya masuk objek tidak menenggelamkan bunyi aksi lain.
const ISIPADU_DB: Dictionary = {
	"mob_tanah": -15.0,
	"mob_terbang": -17.0,
	"ikan": -16.0,
	"semut": -19.0,
	"meteorit": -13.0,
	"mayat": -18.0,
	"tuai": -18.0,
}


static func _server_audio() -> bool:
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null or pokok.root == null:
		return false
	var nm := pokok.root.get_node_or_null("NetworkManager")
	return nm != null and bool(nm.get("mod_server"))


## Benar selagi objek baru belum siap masuk (kunci interaksi sementara).
static func sedang_masuk(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	if not nod.has_meta("masuk_sampai"):
		return false
	return Time.get_ticks_msec() < int(nod.get_meta("masuk_sampai"))


## Tebak jenis animasi daripada scene/sekolah mob yang sudah wujud.
static func jenis_mob(nod: Node) -> String:
	if nod == null:
		return JENIS_MOB_TANAH
	if nod.is_in_group("Lebah"):
		return JENIS_MOB_TERBANG
	if nod.get("jenis_semut") != null:
		return JENIS_SEMUT
	var laluan := str(nod.get("scene_file_path"))
	if laluan.contains("Lebah") or laluan.contains("CritterBiome"):
		return JENIS_MOB_TERBANG
	if laluan.contains("Piranha") or laluan.contains("PutterFish") or laluan.contains("GalaxyFish"):
		return JENIS_IKAN
	if nod.is_in_group("Ikan"):
		return JENIS_IKAN
	return JENIS_MOB_TANAH


## Mulakan animasi masuk untuk satu nod yang sudah masuk pokok dan berada di
## posisi akhir. Pilihan: durasi, faktor, naik_y, skala, fade.
static func mainkan(nod: Node2D, jenis: String = JENIS_MOB_TANAH, pilihan: Dictionary = {}) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	var tempoh: float = float(pilihan.get("durasi", TEMPOH.get(jenis, 0.45)))
	nod.set_meta("masuk_sampai", Time.get_ticks_msec() + int(ceil(tempoh * 1000.0)))
	if _server_audio():
		return
	if not nod.is_inside_tree():
		return
	if nod.has_meta("masuk_dijalankan"):
		return
	nod.set_meta("masuk_dijalankan", true)
	var bunyi: String = str(pilihan.get("bunyi", BUNYI.get(jenis, "masuk_tanah")))
	var db: float = float(pilihan.get("isipadu", ISIPADU_DB.get(jenis, -16.0)))
	var k = KESAN_NOD.new()
	k.siapkan(nod, jenis, tempoh, pilihan, bunyi, db)
	nod.add_child(k)


## Animasi masuk berkelompok untuk hiasan/isian statik biome (fade lembut sahaja,
## satu Tween dikongsi, tiada emitter). Selamat kerana tidak menyentuh
## scale/rotation/position yang dipakai grid dan ujian.
static func mainkan_hiasan(senarai: Array, pos_bunyi: Vector2 = Vector2.INF) -> void:
	if _server_audio():
		return
	var ibu: Node = null
	var data: Array = []
	for n in senarai:
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not (n as Node).is_inside_tree() or n.has_meta("masuk_hias"):
			continue
		var vis: CanvasItem = null
		if n is Sprite2D:
			vis = n as CanvasItem
		else:
			var s := (n as Node).get_node_or_null("Sprite2D")
			if s is Sprite2D:
				vis = s as CanvasItem
			else:
				for c in (n as Node).get_children():
					if c is Sprite2D:
						vis = c as CanvasItem
						break
		if vis == null or not is_instance_valid(vis):
			continue
		n.set_meta("masuk_hias", true)
		var asal: Color = vis.self_modulate
		vis.self_modulate = Color(asal.r, asal.g, asal.b, 0.0)
		data.append({"vis": vis, "asal": asal})
		if ibu == null:
			ibu = n
	if data.is_empty() or ibu == null:
		return
	var tw := ibu.create_tween()
	tw.set_parallel(true)
	for i in data.size():
		var d: Dictionary = data[i]
		var vis2: CanvasItem = d["vis"]
		if not is_instance_valid(vis2):
			continue
		tw.tween_property(vis2, "self_modulate", d["asal"], 0.5) \
			.set_delay(minf(float(i) * 0.008, 0.18)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if pos_bunyi.is_finite():
		Sfx.mainkan_di("masuk_hias", pos_bunyi, -19.0)
