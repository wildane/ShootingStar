extends Node

const DurabilityRef := preload("res://scene/Item/Durability.gd")
const SkillRef := preload("res://scene/Skill/Skill.gd")

@export_group("Player Health Settings")
@export var max_hp: int = 10

var hp: int = 10
var _max_hp_asas: int = 10
var is_dead: bool = false
## Cheat mode: serangan tidak mengurangkan HP langsung.
var kebal: bool = false
var active_hit_tween: Tween = null

@onready var player = get_parent()

# ==========================================
# AUTO-PULIH HP: HP PILL (3 HP) / PROTEIN DRINK (1 HP)
# ==========================================
# Disimpan di komponen HP sendiri (bukan autoload) supaya ia tetap berjalan
# walau di mana projek dibuka. Pil dimakan untuk luka >= 3 HP, protein drink
# untuk luka kecil; kedua-duanya berkongsi cooldown 5 saat.
const ID_PROTEIN_DRINK: String = "item_0012"
const NAMA_PROTEIN_DRINK: String = "Protein Drink"
const IKON_PROTEIN_DRINK: Texture2D = preload("res://scene/Item/0012ProteinDrink/Image_protein_drink.png")
const PEMULIHAN_PROTEIN: int = 1

const ID_HP_PILL: String = "item_0013"
const NAMA_HP_PILL: String = "HP Pill"
const IKON_HP_PILL: Texture2D = preload("res://scene/Item/0013HPPill/Image_hp_pill.png")
const PEMULIHAN_PIL: int = 3

const COOLDOWN_PULIH: float = 5.0
var _baki_cooldown_pulih: float = 0.0

# ==========================================
# PERISAI MAGNETIK: ATTACHMENT BERDURABILITY 10
# ==========================================
# Shield mesti berada dalam slot Attachment. Setiap serangan mob yang disekat
# tolak 1 durability; <= 5 diserap penuh, > 5 serap 5 sahaja dan baki masuk
# sebagai serangan mob biasa. Durability 0 tidak berfungsi, item kekal slot.
const PerisaiMagnetikRef := preload("res://scene/astro/PerisaiMagnetik.gd")
const ID_MAGNETIC_SHIELD: String = "item_0014"
const IKON_MAGNETIC_SHIELD: Texture2D = preload("res://scene/Item/0014MagneticShield/Image_shield.png")
const WARNA_PERISAI := Color(0.6, 1.0, 1.0, 1.0)

# Gelembung bulat bercahaya di sekeliling pemain (bukan ikon petak).
const SKRIP_KESAN_PERISAI: GDScript = preload("res://scene/astro/ShieldVisual.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const IKON_MATI_TEX: Texture2D = preload("res://assets/ui/ikon_mati.png")
## Selepas mati, pemain kekal dalam state mati selama ini sebelum skrin respawn.
const MASA_MATI_SEBELUM_RESPAWN: float = 1.5
const IKON_MATI_JARAK: float = -16.0
const IKON_MATI_SKALA: float = 0.0625
var _kesan_perisai: Node2D = null
var _ikon_mati: Sprite2D = null
var _masa_ikon_mati: float = 0.0
var _gen_mati: int = 0
var _dalam_state_mati: bool = false
## Multiplayer: HP dimiliki server. Klien hanya papar nilai rasmi dan hantar
## permintaan (makan HP Pill / Protein Drink, respawn) ke server.
var rangkaian := false
## Multiplayer pemain jauh: stok perisai datang daripada snapshot server,
## bukan inventori tempatan (pemain jauh tiada dalam kumpulan Player).
var guna_perisai_mp := false
var perisai_mp_aktif := false

func _ready() -> void:
	_max_hp_asas = max_hp
	_kemas_kini_skill_hp(true)
	hp = max_hp
	var sm := get_node_or_null("/root/SkillManager")
	if sm != null and sm.has_signal("skill_berubah") and not sm.skill_berubah.is_connected(_on_skill_berubah):
		sm.skill_berubah.connect(_on_skill_berubah)

func _on_skill_berubah() -> void:
	_kemas_kini_skill_hp(false)

## HP maksimum ikut skill Toughness (SP). MP guna max_hp daripada server.
func _kemas_kini_skill_hp(awal: bool = false) -> void:
	if rangkaian:
		return
	var tambah: int = int(round(SkillRef.nilai_tempatan("toughness_hp")))
	var baru: int = maxi(1, _max_hp_asas + tambah)
	if awal:
		max_hp = baru
		return
	if baru == max_hp:
		return
	var beza: int = baru - max_hp
	max_hp = baru
	if is_dead or _dalam_state_mati:
		hp = clampi(hp, 0, max_hp)
	else:
		hp = clampi(hp + maxi(beza, 0), 0, max_hp)

func _process(delta: float) -> void:
	if _baki_cooldown_pulih > 0.0:
		_baki_cooldown_pulih = maxf(_baki_cooldown_pulih - delta, 0.0)
	if not rangkaian:
		_cuba_pulih_hp()
	_kemas_kini_kesan_perisai()
	if is_instance_valid(_ikon_mati) and _ikon_mati.visible:
		_masa_ikon_mati += delta
		_ikon_mati.position.y = IKON_MATI_JARAK - 2.0 + sin(_masa_ikon_mati * 3.0) * 2.0

## Kosongkan semua equipment (slot peralatan) pada pemain.
func _kosongkan_equipment_pemain() -> void:
	if not is_instance_valid(player):
		return
	EquipAuroraRef.set_slot_items(player, {})
	EquipSenjataRef.set_slot_items(player, {})
	EquipSenjataRef.set_senjata_aktif(player, "")

## Tambah entri equipment yang sedang dipakai ke senarai barang jatuh jika
## entri itu tiada dalam inventori (biasanya item kekal dalam inventori).
func _tambah_equip_jatuh(barang: Array, baki_inv: Dictionary, id_eq: String, data_eq: Dictionary) -> void:
	if id_eq.is_empty():
		return
	if int(baki_inv.get(id_eq, 0)) > 0:
		baki_inv[id_eq] = int(baki_inv[id_eq]) - 1
		return
	var salinan: Dictionary = data_eq.duplicate(true) if not data_eq.is_empty() else EquipSenjataRef.data_lalai(id_eq)
	salinan["id"] = id_eq
	if int(salinan.get("kuantiti", 0)) <= 0:
		salinan["kuantiti"] = 1
	barang.append(salinan)

func _tambah_equipment_ke_senarai_jatuh(barang: Array) -> void:
	if not is_instance_valid(player):
		return
	var baki_inv: Dictionary = {}
	for e in barang:
		if typeof(e) == TYPE_DICTIONARY:
			var id_e := str(e.get("id", ""))
			if id_e != "":
				baki_inv[id_e] = int(baki_inv.get(id_e, 0)) + maxi(1, int(e.get("kuantiti", 1)))
	var items: Dictionary = EquipAuroraRef.slot_items(player)
	for slot in items.keys():
		var id_eq := str(items.get(slot, ""))
		if id_eq.is_empty():
			continue
		var data_eq: Dictionary = EquipAuroraRef.data_item(str(slot))
		if data_eq.is_empty() or str(data_eq.get("id", "")) != id_eq:
			data_eq = {"id": id_eq, "nama": id_eq, "ikon": null, "ikon_path": "",
				"scene_path": "", "kuantiti": 1}
		_tambah_equip_jatuh(barang, baki_inv, id_eq, data_eq)
	var tw: Dictionary = EquipSenjataRef.slot_items(player)
	for slot_tw in EquipSenjataRef.SLOTS:
		var id_tw := str(tw.get(str(slot_tw), ""))
		if id_tw.is_empty():
			continue
		var data_tw: Dictionary = EquipSenjataRef.data_slot(player, str(slot_tw))
		if data_tw.is_empty() or str(data_tw.get("id", "")) != id_tw:
			data_tw = EquipSenjataRef.data_lalai(id_tw)
		_tambah_equip_jatuh(barang, baki_inv, id_tw, data_tw)

## Tetapkan HP rasmi dari server (multiplayer). baki_mati = baki saat
## sebelum skrin respawn keluar (dikira oleh server).
func _pemain_ui_tempatan() -> bool:
	if not is_instance_valid(player):
		return false
	if player.has_meta("local"):
		return bool(player.get_meta("local"))
	return not rangkaian


func pakai_hp_server(nilai: int, mati: bool = false, baki_mati: float = 1.5) -> void:
	hp = clampi(nilai, 0, max_hp)
	if mati:
		hp = 0
		is_dead = true
		_kosongkan_equipment_pemain()
		if not _dalam_state_mati:
			_masuk_state_mati(false)
			_jadualkan_skrin_respawn(_gen_mati, baki_mati)
	elif is_dead or _dalam_state_mati:
		_gen_mati += 1
		_dalam_state_mati = false
		is_dead = false
		_kosongkan_equipment_pemain()
		set_ikon_mati_aktif(false)
		player.set_physics_process(true)
		player.set_process(true)
		if player is CharacterBody2D:
			(player as CharacterBody2D).set_collision_layer_value(1, true)
			(player as CharacterBody2D).set_collision_mask_value(1, true)
			var sprite := _find_player_sprite()
			if is_instance_valid(sprite):
				sprite.modulate = Color.WHITE
		# Respawn di luar aliran butang (contoh server hidupkan semula): tutup
		# pop-up mati jika masih terbuka. Semasa butang Respawn memanggil
		# selesaikan_state_mati, _sedang_respawn benar jadi pop-up sudah ditutup.
		if player.has_node("RespawnComponent"):
			var rc := player.get_node("RespawnComponent")
			if rc.has_method("tutup_popup_mati") and not bool(rc.get("_sedang_respawn")):
				rc.call("tutup_popup_mati")
	if not mati:
		_bersihkan_kunci_ui_mati_bila_hidup()

## Kunci UI mati yang tersangkut (contoh selepas relog MP) dibersihkan bila
## vital server sahkan pemain masih hidup. Pemain yang benar-benar mati
## (mati = true) kekal dikunci sehingga respawn disahkan.
func _bersihkan_kunci_ui_mati_bila_hidup() -> void:
	if not _pemain_ui_tempatan():
		return
	if LapisanPanelUI.ui_dikunci(self):
		LapisanPanelUI.buka_kunci_ui_mati(self)
		return
	if not is_inside_tree():
		return
	if get_tree().get_first_node_in_group(LapisanPanelUI.GRUP_PENGHADANG_MATI) != null:
		LapisanPanelUI.buka_kunci_ui_mati(self)

## Multiplayer: kesan luka/perisai daripada server tanpa ubah HP (HP rasmi
## sudah datang melalui mesej vital). Guna semula kesan single player.
func papar_kesan_kerosakan(jumlah: float, perisai: bool = false,
		baki_perisai: int = 0, pulih: String = "", mati: bool = false) -> void:
	if perisai:
		if guna_perisai_mp:
			perisai_mp_aktif = baki_perisai > 0
		_papar_kesan_perisai()
		_popup_perisai("Shield blocked  x" + str(baki_perisai))
		if jumlah <= 0.0:
			return
	if not is_instance_valid(player):
		return
	if jumlah > 0.0:
		DamageNumber.tunjuk(player, player.global_position, jumlah)
	if is_dead or mati:
		return
	if pulih == "pil":
		DropComponent.tunjuk_popup_bahan(
			IKON_HP_PILL, -1, NAMA_HP_PILL, player.global_position, player
		)
	elif pulih == "protein":
		DropComponent.tunjuk_popup_bahan(
			IKON_PROTEIN_DRINK, -1, NAMA_PROTEIN_DRINK, player.global_position, player
		)
	var target_sprite = _find_player_sprite()
	if is_instance_valid(target_sprite):
		_trigger_hit_flash_effect(target_sprite)

## Multiplayer: visual mati tanpa menetapkan HP (HP sudah ditetapkan server).
## Mati dalam kapal: guna logik exit sedia ada supaya pemain keluar kapal,
## kawalan kapal lepas dan senjata/drill off. Kemudian kunci kawalan pemain
## sehingga RespawnComponent menampakkan semula karakter.
func _keluarkan_dari_kapal_dan_kunci_kawalan() -> void:
	if player.has_node("RespawnComponent"):
		var rc = player.get_node("RespawnComponent")
		if rc.has_method("keluarkan_pemain_dari_kapal"):
			rc.call("keluarkan_pemain_dari_kapal")
	var sm = player.get_node_or_null("StateMachine")
	if sm != null:
		if sm.has_method("_kosongkan_semua_sentuhan"):
			sm.call("_kosongkan_semua_sentuhan")
		sm.set_process_input(false)
		sm.set_process_unhandled_input(false)
		sm.set_physics_process(false)

func play_player_mati_visual_sahaja() -> void:
	is_dead = true
	_masuk_state_mati(false)

## Ikon tengkorak terapung di atas kepala, nampak kepada semua klien.
func set_ikon_mati_aktif(aktif: bool) -> void:
	if not is_instance_valid(player):
		return
	if aktif:
		if not is_instance_valid(_ikon_mati):
			_ikon_mati = Sprite2D.new()
			_ikon_mati.name = "IkonMati"
			_ikon_mati.texture = IKON_MATI_TEX
			_ikon_mati.scale = Vector2(IKON_MATI_SKALA, IKON_MATI_SKALA)
			_ikon_mati.position = Vector2(0, IKON_MATI_JARAK)
			_ikon_mati.z_index = 20
			player.add_child(_ikon_mati)
		_ikon_mati.visible = true
		_ikon_mati.modulate = Color.WHITE
		_ikon_mati.position = Vector2(0, IKON_MATI_JARAK)
		_masa_ikon_mati = 0.0
	elif is_instance_valid(_ikon_mati):
		_ikon_mati.visible = false

## Masuk state mati: HP sifar, equipment/weapon jatuh, kawalan dikunci,
## ikon tengkorak kekal, satu bunyi mati, kemudian skrin respawn selepas 1.5 s.
func _masuk_state_mati(plays_sound: bool) -> void:
	if _dalam_state_mati:
		return
	_dalam_state_mati = true
	is_dead = true
	_gen_mati += 1
	hp = 0
	set_ikon_mati_aktif(true)
	if plays_sound:
		Sfx.mainkan("mati", -6.0)
	if active_hit_tween and active_hit_tween.is_valid():
		active_hit_tween.kill()
	_kosongkan_equipment_pemain()
	_keluarkan_dari_kapal_dan_kunci_kawalan()
	if _pemain_ui_tempatan():
		# Tutup semua UI/panel serta-merta dan sekat input GUI sampai respawn.
		LapisanPanelUI.kunci_ui_mati(self)
		if is_instance_valid(player) and player.has_node("RespawnComponent"):
			var rc_mati = player.get_node("RespawnComponent")
			if rc_mati.has_method("_tutup_mod_bina"):
				rc_mati.call("_tutup_mod_bina")
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.set_process(false)
		if player is CharacterBody2D:
			player.velocity = Vector2.ZERO
			player.set_collision_layer_value(1, false)
			player.set_collision_mask_value(1, false)
	var target_sprite = _find_player_sprite()
	if is_instance_valid(target_sprite):
		var tw = create_tween().set_loops(4)
		tw.tween_property(target_sprite, "modulate", Color(5.0, 5.0, 5.0, 1.0), 0.05)
		tw.tween_property(target_sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.05)
		var fade_tw = create_tween()
		fade_tw.tween_property(target_sprite, "modulate:a", 0.0, 0.5)

func _jadualkan_skrin_respawn(gen: int, baki: float) -> void:
	var tunggu: float = maxf(baki, 0.0)
	if tunggu > 0.0:
		await get_tree().create_timer(tunggu).timeout
	if not is_inside_tree() or gen != _gen_mati or not _dalam_state_mati or not is_dead:
		return
	if not is_instance_valid(player):
		return
	if player.has_node("RespawnComponent"):
		player.get_node("RespawnComponent").execute_player_respawn(self, _find_player_sprite())

## Tamatkan state mati (dipanggil RespawnComponent semasa pemain dihidupkan).
func selesaikan_state_mati() -> void:
	_gen_mati += 1
	_dalam_state_mati = false
	is_dead = false
	set_ikon_mati_aktif(false)
	if _pemain_ui_tempatan():
		LapisanPanelUI.buka_kunci_ui_mati(self)

func _cuba_pulih_hp() -> void:
	# Multiplayer: server yang tentukan makan HP Pill / Protein Drink.
	if rangkaian:
		_cuba_pulih_rangkaian()
		return
	# Pil diutamakan untuk luka besar supaya 3 HP tidak membazir.
	if _cuba_makan_pil():
		return
	_cuba_minum_protein()

# Multiplayer: minta server makan item (server semak stok dan cooldown).
func _cuba_pulih_rangkaian() -> void:
	if not _boleh_pulih():
		return
	if max_hp - hp >= PEMULIHAN_PIL:
		if InventoryManager.bilangan_item(ID_HP_PILL) <= 0:
			return
		if _minta_vital({"aksi": "makan_pil"}):
			_baki_cooldown_pulih = COOLDOWN_PULIH
			DropComponent.tunjuk_popup_bahan(IKON_HP_PILL, -1, NAMA_HP_PILL, player.global_position, player)
		return
	if InventoryManager.bilangan_item(ID_PROTEIN_DRINK) <= 0:
		return
	if _minta_vital({"aksi": "minum_protein"}):
		_baki_cooldown_pulih = COOLDOWN_PULIH
		DropComponent.tunjuk_popup_bahan(IKON_PROTEIN_DRINK, -1, NAMA_PROTEIN_DRINK, player.global_position, player)

func _minta_vital(data: Dictionary) -> bool:
	var penghantar := get_tree().get_first_node_in_group("MultiplayerWorld")
	if penghantar == null or not penghantar.has_method("hantar_vital"):
		return false
	return bool(penghantar.call("hantar_vital", data))

func _boleh_pulih() -> bool:
	if not is_inside_tree() or is_dead or hp <= 0 or hp >= max_hp:
		return false
	if _baki_cooldown_pulih > 0.0:
		return false
	# Hanya pemain (bukan mob) yang makan/minum.
	if not is_instance_valid(player) or not player.is_in_group("Player"):
		return false
	return true

# Makan satu HP Pill kalau luka sekurang-kurangnya 3 HP dan stok ada.
func _cuba_makan_pil() -> bool:
	if not _boleh_pulih():
		return false
	if max_hp - hp < PEMULIHAN_PIL:
		return false
	if InventoryManager.bilangan_item(ID_HP_PILL) <= 0:
		return false
	if not InventoryManager.tolak_item(ID_HP_PILL, 1):
		return false

	hp = mini(hp + PEMULIHAN_PIL, max_hp)
	_baki_cooldown_pulih = COOLDOWN_PULIH
	DropComponent.tunjuk_popup_bahan(
		IKON_HP_PILL, -1, NAMA_HP_PILL, player.global_position, player
	)
	print("HP Pill: dimakan automatik. HP sekarang ", hp, "/", max_hp)
	return true

# Minum satu Protein Drink kalau HP di bawah maksimum dan stok ada.
func _cuba_minum_protein() -> void:
	if not _boleh_pulih():
		return
	if not InventoryManager.tolak_item(ID_PROTEIN_DRINK, 1):
		return

	hp = mini(hp + PEMULIHAN_PROTEIN, max_hp)
	_baki_cooldown_pulih = COOLDOWN_PULIH
	DropComponent.tunjuk_popup_bahan(
		IKON_PROTEIN_DRINK, -1, NAMA_PROTEIN_DRINK, player.global_position, player
	)
	print("Protein Drink: dimimum automatik. HP sekarang ", hp, "/", max_hp)

## Multiplayer pemain jauh: tetapkan durability perisai daripada snapshot server.
func set_perisai_mp(baki: int) -> void:
	guna_perisai_mp = true
	perisai_mp_aktif = baki > 0 and not is_dead
	_kemas_kini_kesan_perisai()

## Data Magnetic Shield dalam slot Attachment yang masih berfungsi (dura > 0).
func _data_perisai_slot() -> Dictionary:
	if not is_instance_valid(player):
		return {}
	if EquipSenjataRef.item_slot(player, PerisaiMagnetikRef.SLOT) != ID_MAGNETIC_SHIELD:
		return {}
	var d: Dictionary = DurabilityRef.data_alat(player, PerisaiMagnetikRef.SLOT)
	if d.is_empty() or str(d.get("id", "")) != ID_MAGNETIC_SHIELD:
		return {}
	if not PerisaiMagnetikRef.aktif(ID_MAGNETIC_SHIELD, DurabilityRef.nilai(d)):
		return {}
	return d

func perisai_sedia() -> bool:
	if is_dead:
		return false
	if guna_perisai_mp:
		return perisai_mp_aktif
	if not is_instance_valid(player) or not player.is_in_group("Player"):
		return false
	return not _data_perisai_slot().is_empty()

## Satu serangan mob melalui logik kongsi PerisaiMagnetik. Pulangkan hasil
## {diserap, baki, dura, perisai}. Shield kekal dalam slot walaupun dura 0.
func _serap_dengan_perisai(jumlah: float) -> Dictionary:
	if not perisai_sedia():
		return PerisaiMagnetikRef.serap(jumlah, 0)
	var d: Dictionary = _data_perisai_slot()
	if d.is_empty():
		return PerisaiMagnetikRef.serap(jumlah, 0)
	var hasil: Dictionary = PerisaiMagnetikRef.serap(jumlah, DurabilityRef.nilai(d))
	if bool(hasil.get("perisai", false)):
		var dura_baru: int = int(hasil.get("dura", 0))
		EquipSenjataRef.set_dura_slot(player, PerisaiMagnetikRef.SLOT, dura_baru)
		_papar_kesan_perisai()
		_popup_perisai("Shield blocked  x" + str(dura_baru))
		print("Magnetic Shield: diserap ", float(hasil.get("diserap", 0.0)), " baki ", float(hasil.get("baki", 0.0)), " durability: ", dura_baru)
	return hasil

## Keserasian: cuba serap satu serangan; true bila shield menyekat serangan.
func _cuba_serap_dengan_perisai(jumlah: float = 1.0) -> bool:
	return bool(_serap_dengan_perisai(jumlah).get("perisai", false))

func _popup_perisai(teks: String) -> void:
	if not is_instance_valid(player):
		return
	DropComponent.tunjuk_popup_terapung(
		IKON_MAGNETIC_SHIELD, teks, player.global_position, self, WARNA_PERISAI
	)

# Glow perisai hanya menyala bila shield dalam slot Attachment dan berfungsi.
func _kemas_kini_kesan_perisai() -> void:
	if not perisai_sedia():
		if is_instance_valid(_kesan_perisai):
			_kesan_perisai.call("set_aktif", false)
		return
	if not is_instance_valid(_kesan_perisai):
		_kesan_perisai = _cipta_kesan_perisai()
	if not is_instance_valid(_kesan_perisai):
		return
	_kesan_perisai.call("set_aktif", true)

# Cipta glow sebagai anak pemain supaya ia ikut bergerak secara automatik.
func _cipta_kesan_perisai() -> Node2D:
	if not is_instance_valid(player):
		return null
	var glow: Node2D = SKRIP_KESAN_PERISAI.new()
	glow.name = "KesanPerisai"
	player.add_child(glow)
	return glow

# Kilauan glow sekejap sebagai tanda serangan diserap.
func _papar_kesan_perisai() -> void:
	if not is_instance_valid(_kesan_perisai):
		_kesan_perisai = _cipta_kesan_perisai()
	if not is_instance_valid(_kesan_perisai):
		return
	_kesan_perisai.call("set_aktif", true)
	_kesan_perisai.call("kilat")

## `dari_mob` true hanya untuk serangan mob sebenar. Tick status, damage diri
## dan sumber persekitaran lain tidak menolak durability peralatan/perisai.
func take_damage(amount: float, dari_mob: bool = false) -> void:
	if is_dead or _dalam_state_mati: return
	if kebal: return
	# Multiplayer: HP rasmi di server. Minta server kurangkan HP.
	if rangkaian:
		_minta_vital({"aksi": "kerosakan", "jumlah": float(amount)})
		return

	var baki: float = amount
	# Perisai magnetik: serap sehingga 5; baki jadi serangan mob biasa.
	if dari_mob and baki > 0.0:
		baki = float(_serap_dengan_perisai(baki).get("baki", baki))
		if baki <= 0.0:
			return
	
	hp = maxi(hp - int(baki), 0)
	if baki > 0.0:
		SkillRef.catat_tempatan("damage_taken", 1)
	# Space Suit: tolak 5 durability setiap 1 damage serangan mob.
	if dari_mob and baki > 0.0 and is_instance_valid(player) \
			and EquipAuroraRef.item_slot(player, "body") == DurabilityRef.ID_SUIT:
		var susut_suit: int = DurabilityRef.susut_kerosakan_suit(baki)
		if susut_suit > 0:
			DurabilityRef.kurangkan_aurora(player, "body", susut_suit)
	# Space Helmet: tolak 5 durability setiap 1 damage serangan mob.
	if dari_mob and baki > 0.0 and is_instance_valid(player) \
			and EquipAuroraRef.item_slot(player, "head") == DurabilityRef.ID_HELMET:
		var susut_helm: int = DurabilityRef.susut_kerosakan_helmet(baki)
		if susut_helm > 0:
			DurabilityRef.kurangkan_aurora(player, "head", susut_helm)
	# Basic EVA Jetpack: tolak 5 durability setiap 1 damage serangan mob.
	if dari_mob and baki > 0.0 and is_instance_valid(player) \
			and EquipAuroraRef.item_slot(player, "backpack") == DurabilityRef.ID_BACKPACK:
		var susut_jet: int = DurabilityRef.susut_kerosakan_jetpack(baki)
		if susut_jet > 0:
			DurabilityRef.kurangkan_aurora(player, "backpack", susut_jet)
	print("PLAYER HP -> Hits left: ", hp, " / ", max_hp)

	# Nombor damage terapung di atas player (HP kekal dipaparkan di HUD skrin)
	if is_instance_valid(player):
		DamageNumber.tunjuk(player, player.global_position, baki)
	
	if hp <= 0:
		play_player_death_sequence()
	else:
		_cuba_pulih_hp()
		var target_sprite = _find_player_sprite()
		if is_instance_valid(target_sprite):
			_trigger_hit_flash_effect(target_sprite)
		else:
			print("Ralat Visual: HealthComponent gagal jumpa sebarang Sprite pada Player!")

func _find_player_sprite() -> Node2D:
	if player.get("sprite") != null:
		return player.get("sprite")
	if player.has_node("Sprite2D"):
		return player.get_node("Sprite2D")
	if player.has_node("AnimatedSprite2D"):
		return player.get_node("AnimatedSprite2D")
	var cadangan: Node2D = null
	for child in player.get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			# Ikon tengkorak bukan sprite karakter: jangan sekali-kali difade
			# atau dikilatkan oleh animasi mati.
			if child == _ikon_mati or str(child.name) == "IkonMati":
				continue
			if (child as CanvasItem).visible:
				return child
			if cadangan == null:
				cadangan = child
	return cadangan

func _trigger_hit_flash_effect(sprite_node: Node2D) -> void:
	if not is_instance_valid(sprite_node): return
	if active_hit_tween and active_hit_tween.is_valid():
		active_hit_tween.kill()

	var hit_color = Color(3.5, 0.2, 0.2, 1.0)
	var original_color = Color.WHITE

	active_hit_tween = create_tween()
	active_hit_tween.tween_property(sprite_node, "modulate", hit_color, 0.05)
	active_hit_tween.tween_property(sprite_node, "modulate:a", 0.2, 0.05)
	active_hit_tween.tween_property(sprite_node, "modulate", original_color, 0.05)
	active_hit_tween.tween_property(sprite_node, "modulate:a", 1.0, 0.05)
	active_hit_tween.tween_property(sprite_node, "modulate", hit_color, 0.05)
	active_hit_tween.tween_property(sprite_node, "modulate:a", 0.2, 0.05)
	active_hit_tween.tween_property(sprite_node, "modulate", original_color, 0.05)
	active_hit_tween.tween_property(sprite_node, "modulate:a", 1.0, 0.05)

func play_player_death_sequence() -> void:
	if _dalam_state_mati:
		return
	is_dead = true
	hp = 0
	if rangkaian:
		# HP 0 ditetapkan oleh server (mesej vital); visual mati sama seperti
		# single player, respawn diminta ke server.
		play_player_mati_visual_sahaja()
		_jadualkan_skrin_respawn(_gen_mati, MASA_MATI_SEBELUM_RESPAWN)
		return
	
	# Part 14 (SP): semua barang dalam inventori jatuh sebagai beg di posisi mati,
	# termasuk equipment yang sedang dipakai. Equipment dikosongkan serta-merta.
	# Server MP melakukan drop ini secara autoritatif dalam server_vital.gd.
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null and inv.get("senarai_barang") != null:
		var _Beg = load("res://scene/level_3/build_system/beg/BegBarang.gd")
		if _Beg != null:
			var barang_jatuh: Array = (inv.senarai_barang as Array).duplicate(true)
			_tambah_equipment_ke_senarai_jatuh(barang_jatuh)
			inv.senarai_barang.clear()
			_kosongkan_equipment_pemain()
			if inv.has_method("kemas_kini_selepas_batch"):
				inv.kemas_kini_selepas_batch()
			if not barang_jatuh.is_empty():
				var ibu: Node = get_tree().current_scene if get_tree().current_scene != null else player.get_parent()
				# Beg pemain mati mesti di coordinate tepat lokasi mati.
				_Beg.spawn(ibu, player.global_position, barang_jatuh)
	
	_masuk_state_mati(true)
	await get_tree().create_timer(MASA_MATI_SEBELUM_RESPAWN).timeout
	if not is_inside_tree() or not _dalam_state_mati or not is_dead:
		return
	if not is_instance_valid(player):
		return
	
	# 🌟 PANGGIL RESPAWN COMPONENT YANG BAHARU SECARA SELAMAT 🌟
	var target_sprite = _find_player_sprite()
	if player.has_node("RespawnComponent"):
		player.get_node("RespawnComponent").execute_player_respawn(self, target_sprite)
	else:
		print("Ralat Aliran: Node anak 'RespawnComponent' tidak dijumpai pada Player!")
		# Pelan sandaran jika anda terlupa pasang node: hidupkan cara lama
		player.global_position = PlatformSpawn.POSISI_SPAWN
		hp = max_hp
		selesaikan_state_mati()
		var status_fallback := player.get_node_or_null("StatusPemain")
		if status_fallback != null and status_fallback.has_method("reset_penuh"):
			status_fallback.call("reset_penuh")
		var sm_fallback = player.get_node_or_null("StateMachine")
		if sm_fallback != null:
			var base_fallback = sm_fallback.get_node_or_null("BaseState")
			if base_fallback != null and sm_fallback.has_method("tukar_state"):
				if sm_fallback.get("state_sekarang") != base_fallback:
					sm_fallback.call("tukar_state", base_fallback)
		var platform_fallback := get_tree().get_first_node_in_group("PlatformSpawn") if is_inside_tree() else null
		if platform_fallback != null and platform_fallback.has_method("mainkan_kesan_spawn"):
			platform_fallback.call("mainkan_kesan_spawn")
		if is_instance_valid(target_sprite): target_sprite.modulate = Color.WHITE
		player.set_physics_process(true)
		player.set_process(true)
