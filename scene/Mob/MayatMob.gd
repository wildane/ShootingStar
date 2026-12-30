class_name MayatMob
extends Area2D

const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const SkillRef := preload("res://scene/Skill/Skill.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")

## Mayat mob yang boleh di-harvest pemain.
##
## Bilangan harvest ikut HP maksimum mob yang mati (contoh HP 5 = 5 kali
## harvest). Setiap harvest berjalan seperti melombong meteorit: satu ketukan
## segera bila pemain menyentuh mayat, kemudian satu ketukan setiap
## `sela_harvest` saat selagi pemain masih di dalam kawasan mayat. Setiap
## ketukan memberi satu item daripada DropComponent mayat itu, dan mayat hilang
## selepas harvest terakhir.

@export var jumlah_harvest: int = 5
## Had atas jumlah harvest (0 = tiada had). MayatHusk set 3 supaya mob yang
## menulis semula jumlah_harvest ikut max_hp (HuskLurker, Raider, boss) kekal
## 3 ketukan.
@export var had_harvest: int = 0
@export var sela_harvest: float = 1.0
## Damage racun setiap ketukan harvest (0 = tiada). Mayat Puffer Fish = 1,
## sama dengan bite_damage Puffer Fish hidup; setiap ketuk kena pemain melalui
## HealthComponent.take_damage(..., true) supaya perisai, durability gear dan
## popup sama seperti serangan mob.
@export var racun_ketuk: int = 0
## Masa mayat muncul secara pudar selepas ikan mati.
@export var masa_muncul: float = 0.3
## Masa sebelum mayat hilang sendiri (saat). 0 = tiada despawn.
@export var masa_despawn: float = 0.0

@export_group("Animasi Mati")
## Lembaran PNG bingkai-demi-bingkai untuk mayat ini. Kosong = rupa statik.
## Bingkai disusun ke kanan, setiap satu selebar tekstur dibahagi `bingkai_animasi`.
@export var animasi_mati: Texture2D = null
@export var bingkai_animasi: int = 10
@export var fps_animasi: float = 15.0

var _baki: int = 0
var _pemain_di_dalam: bool = false
var _pemain_harvest: Node2D = null
var _masa: float = 0.0
var _umur: float = 0.0
var _skala_asal: Vector2 = Vector2.ONE
var _main_anim: bool = false
var _masa_bingkai: float = 0.0
var _warna_asal: Color = Color.WHITE
## Ketukan pertama satu sesi harvest guna harvest_sekali (ketuk + chime).
var _sesi_baru: bool = true
## Cap masa ketuk terakhir pada cermin MP (elak chime berganda).
var _masa_ketuk_server: float = -100.0

@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D")


func _hadkan_baki(nilai: int) -> int:
	var hasil := maxi(nilai, 0)
	if had_harvest > 0:
		hasil = mini(hasil, had_harvest)
	return hasil


func _ready() -> void:
	# Kumpulan ini berguna untuk ujian/sistem lain mencari mayat di dunia.
	add_to_group("Mayat")
	jumlah_harvest = _hadkan_baki(jumlah_harvest)
	_baki = jumlah_harvest
	if _sprite:
		_skala_asal = _sprite.scale
		if animasi_mati != null:
			_mula_animasi()
		_warna_asal = _sprite.modulate
		# Mayat muncul dengan pudar lembut, bukan terus "pop".
		_sprite.modulate.a = 0.0
		var muncul := create_tween()
		muncul.tween_property(_sprite, "modulate:a", _warna_asal.a, masa_muncul)
		# Apungan dimulakan selepas orientasi terakhir ditetapkan oleh pemanggil.
		call_deferred("_mula_apung")


## Mayat ikut rupa sprite lebah yang mati: tekstur, saiz dan putaran sama,
## jadi bentuknya nampak macam lebah masa hidup. Panggil selepas mayat
## dimasukkan ke dalam pokok scen.
func guna_rupa(sprite_asal: Sprite2D, skala: Vector2) -> void:
	if _sprite == null or sprite_asal == null:
		return
	# Mayat beranimasi guna lembaran sendiri: jangan salin tekstur lebah hidup.
	if animasi_mati != null:
		_sprite.offset = sprite_asal.offset
		_sprite.rotation = sprite_asal.rotation
		_skala_asal = skala
		_sprite.scale = skala
		_mula_animasi()
		return
	_sprite.texture = sprite_asal.texture
	_sprite.hframes = sprite_asal.hframes
	_sprite.vframes = sprite_asal.vframes
	_sprite.frame = sprite_asal.frame
	_sprite.flip_h = sprite_asal.flip_h
	_sprite.flip_v = sprite_asal.flip_v
	_sprite.offset = sprite_asal.offset
	_sprite.rotation = sprite_asal.rotation
	_skala_asal = skala
	_sprite.scale = skala


## Pasang lembaran animasi mati dan mula semula dari bingkai pertama.
func _mula_animasi() -> void:
	if _sprite == null:
		return
	_sprite.texture = animasi_mati
	_sprite.hframes = maxi(bingkai_animasi, 1)
	_sprite.vframes = 1
	_sprite.frame = 0
	_masa_bingkai = 0.0
	_main_anim = true


# Jalan bingkai animasi mati sekali sahaja, kemudian kekal pada bingkai akhir.
func _langkah_animasi(delta: float) -> void:
	_masa_bingkai += delta
	var bingkai := int(_masa_bingkai * fps_animasi)
	var akhir := maxi(bingkai_animasi, 1) - 1
	if bingkai >= akhir:
		_sprite.frame = akhir
		_main_anim = false
	else:
		_sprite.frame = bingkai


func _process(delta: float) -> void:
	if masa_despawn > 0.0 and _boleh_harvest_tempatan():
		_umur += delta
		if _umur >= masa_despawn:
			_luput_tenang()
			return
	if _main_anim and _sprite:
		_langkah_animasi(delta)
	_kemas_kini_pemain_harvest()
	if not _pemain_di_dalam or _baki <= 0:
		_masa = 0.0
		return
	_masa += delta
	var faktor_speed: float = clampf(SkillRef.darab_tempatan("harvest_speed"), 0.2, 2.0)
	var guna_alat: bool = EquipSenjataRef.tangan_untuk_aksi(_pemain_harvest, "harvest") != ""
	var sela: float = EquipSenjataRef.sela_aksi(sela_harvest / faktor_speed, guna_alat)
	if _masa >= sela:
		_masa = 0.0
		harvest()


func _boleh_harvest_tempatan() -> bool:
	return not bool(get_meta("dari_server", false)) and not NetworkManager.mod_server


func _lepas_meta_pemain(pemain: Node2D) -> void:
	if pemain != null and is_instance_valid(pemain):
		if pemain.has_meta("mayat_harvest_aktif") and pemain.get_meta("mayat_harvest_aktif") == self:
			pemain.remove_meta("mayat_harvest_aktif")


## Pemain mesti bersentuh dalam margin detection yang sama dengan mining
## (bentuk + jejari badan + 8 px) DAN mengadap mayat dalam +/- 60 darjah.
func _kemas_kini_pemain_harvest() -> void:
	if not _boleh_harvest_tempatan():
		_pemain_di_dalam = false
		return
	var calon: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if not (p is Node2D) or not is_instance_valid(p):
			continue
		if not bool(p.get_meta("local", true)):
			continue
		var pemain := p as Node2D
		if not _ialah_pemain(pemain):
			continue
		if BentukLombongRef.pemain_boleh_lombong(pemain, self) \
				and EquipSenjataRef.boleh_aksi_tangan(pemain, "harvest"):
			if SuluhanRef.aksi_disekat_gelap(pemain, global_position, self):
				SuluhanRef.tunjuk_tolak(pemain, "harvest", global_position)
				continue
			calon = pemain
			break
	if calon == _pemain_harvest:
		_pemain_di_dalam = calon != null
		return
	_lepas_meta_pemain(_pemain_harvest)
	_pemain_harvest = calon
	_pemain_di_dalam = calon != null
	_masa = 0.0
	if calon != null:
		_sesi_baru = true
		calon.set_meta("mayat_harvest_aktif", self)
		harvest()


# Mayat terapung perlahan: badan bergolek sedikit dan sprite naik-turun halus,
# supaya nampak seperti bangkai hanyut di angkasa.
func _mula_apung() -> void:
	if not is_inside_tree():
		return
	var rotasi_asas := rotation
	var golek := create_tween().set_loops()
	golek.tween_property(self, "rotation", rotasi_asas - 0.06, 2.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	golek.tween_property(self, "rotation", rotasi_asas + 0.06, 2.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	golek.tween_property(self, "rotation", rotasi_asas, 2.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if _sprite:
		var asas := _sprite.position
		var apung := create_tween().set_loops()
		apung.tween_property(_sprite, "position", asas + Vector2(0, -2.0), 1.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		apung.tween_property(_sprite, "position", asas + Vector2(0, 2.0), 1.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		apung.tween_property(_sprite, "position", asas, 1.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _tanda_ketukan_alat_pemain(pemain: Node) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	if EquipSenjataRef.tangan_untuk_aksi(pemain, "harvest") == "":
		return
	var alat = pemain.get_node_or_null("SpriteAlat")
	if alat != null and alat.has_method("tanda_ketukan"):
		alat.call("tanda_ketukan")

# Satu ketukan harvest: tolak baki, bunyikan kapak + chime +1, dan jatuhkan
# satu item daripada senarai drop mayat ke beg pemain.
func harvest() -> void:
	# Salinan klien (dari_server): server pemilik mayat, jangan harvest tempatan.
	# Server pula guna harvest_server() sahaja supaya satu ketukan klien =
	# satu harvest (proxy pemain server tidak mencetuskan harvest tempatan).
	if get_meta("dari_server", false) or NetworkManager.mod_server:
		return
	if _pemain_harvest != null and is_instance_valid(_pemain_harvest) \
			and not EquipSenjataRef.boleh_aksi_tangan(_pemain_harvest, "harvest"):
		_lepas_meta_pemain(_pemain_harvest)
		_pemain_harvest = null
		_pemain_di_dalam = false
		_masa = 0.0
		return
	if _pemain_harvest != null and is_instance_valid(_pemain_harvest) \
			and SuluhanRef.aksi_disekat_gelap(_pemain_harvest, global_position):
		SuluhanRef.tunjuk_tolak(_pemain_harvest, "harvest", global_position)
		_lepas_meta_pemain(_pemain_harvest)
		_pemain_harvest = null
		_pemain_di_dalam = false
		_masa = 0.0
		return
	if _baki <= 0:
		return
	_baki -= 1
	if _pemain_harvest != null and is_instance_valid(_pemain_harvest):
		var tangan: String = EquipSenjataRef.tangan_untuk_aksi(_pemain_harvest, "harvest")
		if tangan != "":
			DurabilityRef.kurangkan_alat(_pemain_harvest, tangan, 1)
	_ketuk()
	_tanda_ketukan_alat_pemain(_pemain_harvest)
	# Ketukan pertama: harvest_sekali mengandungi satu ketuk kapak + chime.
	# Walaupun pemain terus beredar, satu ketuk + chime tetap berbunyi.
	# Ketukan seterusnya (setiap 1 saat): chime dapat_item sahaja; gelung
	# kapak 4 ketuk/saat diurus oleh AlatVisual.
	Sfx.mainkan_di("harvest_sekali" if _sesi_baru else "dapat_item",
		global_position, -4.0)
	_sesi_baru = false
	var drop := get_node_or_null("DropComponent")
	if drop != null and drop.has_method("trigger_drop"):
		var guna_alat: bool = true
		if _pemain_harvest != null and is_instance_valid(_pemain_harvest):
			guna_alat = EquipSenjataRef.tangan_untuk_aksi(_pemain_harvest, "harvest") != ""
		var banyak_drop: int = 1
		banyak_drop += SkillRef.bilangan_drop_bonus(SkillRef.nilai_tempatan("hunting_drop"), randf()) - 1
		banyak_drop += SkillRef.bilangan_drop_bonus(SkillRef.nilai_tempatan("harvest_yield"), randf()) - 1
		banyak_drop = EquipSenjataRef.jumlah_drop_untuk_aksi(banyak_drop, guna_alat)
		drop.trigger_drop(banyak_drop)
	var sm_skill = get_node_or_null("/root/SkillManager")
	if sm_skill != null:
		sm_skill.call("tambah_aksi", "harvest", 1)
	_racun_pemain(_pemain_harvest)
	if _baki <= 0:
		_hancur()


## Setiap ketukan mayat beracun cedera pemain melalui logik damage mob sedia
## ada (sama seperti AttackComponent Puffer Fish hidup).
func _racun_pemain(pemain: Node2D) -> void:
	if racun_ketuk <= 0 or pemain == null or not is_instance_valid(pemain):
		return
	var hc = pemain.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		hc.call("take_damage", float(racun_ketuk), true)
	elif pemain.has_method("take_damage"):
		pemain.call("take_damage", float(racun_ketuk))
	elif "health" in pemain:
		pemain.set("health", float(pemain.get("health")) - float(racun_ketuk))


## Satu ketukan harvest oleh Mining Ship: baki dan kesan ketukan sama seperti
## harvest pemain, tetapi drop TIDAK dihantar ke InventoryManager pemain.
## Kapal memanggil ini lalu menyimpan item drop dalam inventori kapal sendiri.
func harvest_untuk_kapal() -> void:
	if get_meta("dari_server", false) or NetworkManager.mod_server:
		return
	if _baki <= 0:
		return
	_baki -= 1
	_ketuk()
	var sm_skill = get_node_or_null("/root/SkillManager")
	if sm_skill != null:
		sm_skill.call("tambah_aksi", "harvest", 1)
	# Bunyi kapak/chime diurus pemain pemandu kapal (bukan bunyi ketuk lombong).
	if _baki <= 0:
		_hancur()


## Satu ketukan harvest di pihak server: tolak baki, main kesan ketuk dan
## bunyi, tanpa drop tempatan (server yang pilih dan simpan drop).
func harvest_server() -> void:
	if get_meta("dari_server", false):
		return
	if _baki <= 0:
		return
	_baki -= 1
	_ketuk()
	if _baki <= 0:
		_hancur()


## Pakai rupa sprite mayat daripada data server pada cermin klien.
## Mayat beranimasi guna lembaran animasi scene sendiri; mayat statik ikut
## tekstur, bingkai, flip, offset, putaran dan skala mayat server.
func pakai_rupa_server(data: Dictionary) -> void:
	if _sprite == null or data.is_empty():
		return
	_sprite.offset = Vector2(
		float(data.get("offset_x", _sprite.offset.x)),
		float(data.get("offset_y", _sprite.offset.y))
	)
	_sprite.rotation = float(data.get("rot", _sprite.rotation))
	var skala := Vector2(
		float(data.get("skala_x", _sprite.scale.x)),
		float(data.get("skala_y", _sprite.scale.y))
	)
	_skala_asal = skala
	_sprite.scale = skala
	if animasi_mati != null:
		_mula_animasi()
		return
	var laluan := str(data.get("tekstur", ""))
	if laluan != "" and ResourceLoader.exists(laluan):
		var tekstur = load(laluan)
		if tekstur is Texture2D:
			_sprite.texture = tekstur
	_sprite.hframes = maxi(int(data.get("hframes", _sprite.hframes)), 1)
	_sprite.vframes = maxi(int(data.get("vframes", _sprite.vframes)), 1)
	_sprite.frame = int(data.get("frame", _sprite.frame))
	_sprite.flip_h = bool(data.get("flip_h", _sprite.flip_h))
	_sprite.flip_v = bool(data.get("flip_v", _sprite.flip_v))
	var radius := float(data.get("radius", 0.0))
	if radius > 0.0:
		var bentuk := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if bentuk != null and bentuk.shape is CircleShape2D:
			var bulatan := (bentuk.shape as CircleShape2D).duplicate() as CircleShape2D
			bulatan.radius = radius
			bentuk.shape = bulatan


## Tetapkan baki harvest cermin klien ikut nilai server.
func set_baki_server(baki: int) -> void:
	_baki = _hadkan_baki(baki)


## Ketukan harvest oleh Mining Ship pada cermin klien MP: kesan ketuk dan
## chime +1 sahaja. Tiada bunyi kapak pemain pada kapal lombong.
func kesan_ketuk_kapal_server() -> void:
	_ketuk()
	Sfx.mainkan_di("dapat_item", global_position, -4.0)


## Main kesan ketukan (dan bunyi) pada cermin klien bila server sahkan ketukan.
## Ketukan pertama satu sesi guna harvest_sekali (ketuk + chime); ketukan
## seterusnya guna chime dapat_item. Ambang 1.5 s memisahkan sesi baharu
## (sela_harvest 1 s) supaya ketukan kapak tidak berganda dengan AlatVisual.
func kesan_ketuk_server() -> void:
	_ketuk()
	var sekarang: float = Time.get_ticks_msec() / 1000.0
	var bunyi: String = "dapat_item"
	if sekarang - _masa_ketuk_server > 1.5:
		bunyi = "harvest_sekali"
	_masa_ketuk_server = sekarang
	Sfx.mainkan_di(bunyi, global_position, -4.0)


## Main kesan mayat habis pada cermin klien bila server sahkan baki 0.
func kesan_hancur_server() -> void:
	_hancur()


# Sisa harvest yang masih ada dalam mayat ini.
func baki_harvest() -> int:
	return _baki


# Sentuhan kecil pada sprite supaya setiap ketukan nampak dan terasa.
func _ketuk() -> void:
	if _sprite == null:
		return
	var tw := create_tween()
	tw.tween_property(_sprite, "scale", _skala_asal * 1.12, 0.06)
	tw.parallel().tween_property(_sprite, "modulate", Color(1.6, 1.6, 1.6, 1.0), 0.06)
	tw.tween_property(_sprite, "scale", _skala_asal, 0.12)
	tw.parallel().tween_property(_sprite, "modulate", _warna_asal, 0.12)


func _on_objek_masuk(_target: Node2D) -> void:
	_kemas_kini_pemain_harvest()


func _on_objek_keluar(_target: Node2D) -> void:
	_kemas_kini_pemain_harvest()


func _ialah_pemain(target: Node2D) -> bool:
	if target == null:
		return false
	# Pemain dalam kapal tidak boleh harvest. Dia kena turun dulu.
	if target.is_in_group("DalamKapal"):
		return false
	return target.is_in_group("Player") or target.name == "Player"


# Mayat hilang sendiri selepas masa_despawn tanpa bunyi atau serpihan.
func _luput_tenang() -> void:
	_lepas_meta_pemain(_pemain_harvest)
	_pemain_harvest = null
	_pemain_di_dalam = false
	_masa = 0.0
	queue_free()


# Mayat habis di-harvest: bunyi pecah, serpihan kecil, kemudian dibuang.
func _hancur() -> void:
	Sfx.mainkan_di("pecah", global_position, -4.0)
	_lepas_meta_pemain(_pemain_harvest)
	_pemain_harvest = null
	_pemain_di_dalam = false
	_serpihan()
	queue_free()


# Serpihan pucat terbang keluar bila mayat habis.
func _serpihan() -> void:
	var ibu := get_parent()
	if ibu == null:
		return
	var bunga := CPUParticles2D.new()
	bunga.position = position
	bunga.amount = 10
	bunga.lifetime = 0.45
	bunga.one_shot = true
	bunga.explosiveness = 1.0
	bunga.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	bunga.emission_sphere_radius = 10.0
	bunga.direction = Vector2(0, -1)
	bunga.spread = 180.0
	bunga.gravity = Vector2.ZERO
	bunga.initial_velocity_min = 30.0
	bunga.initial_velocity_max = 70.0
	bunga.scale_amount_min = 0.4
	bunga.scale_amount_max = 1.0
	bunga.color = Color(0.62, 0.68, 0.62)
	ibu.add_child(bunga)
	bunga.emitting = true
	bunga.finished.connect(bunga.queue_free)
