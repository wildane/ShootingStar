extends "res://server/server_snapshot.gd"

## Modul NPC server: PesaTheBot sebagai klien dalaman tanpa soket.
## NPC dihos dalam dunia server (npc/NpcPesa.gd) dan disiarkan melalui
## snapshot "world" yang sama seperti pemain lain. Tiada mesej rangkaian
## dihantar kepada NPC; tindakan lombongnya guna _lombong_meteorit sedia ada.
## Dimatikan lalai dalam MP (server_sesi.gd); hanya hidup dengan --npc=1.

const NpcPesaRef := preload("res://npc/NpcPesa.gd")
const EMAIL_NPC := "npc.pesa@shootingstar.test"
const NAMA_NPC := "PesaTheBot"
const POS_AWAL_NPC := Vector2(144.0, 20.0)

var _npc_host: Node = null
var _npc_id: int = 0
var _npc_id_seterusnya: int = 900001

func _id_npc_seterusnya() -> int:
	while _klien.has(_npc_id_seterusnya):
		_npc_id_seterusnya += 1
	var id := _npc_id_seterusnya
	_npc_id_seterusnya += 1
	return id

func _mula_npc_dunia() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	if _npc_host != null and is_instance_valid(_npc_host):
		return
	var id := _id_npc_seterusnya()
	_npc_id = id
	_klien[id] = {
		"jenis_sambungan": "npc", "ws": null, "enet_id": 0,
		"bot_path": _debug_bot_path_global, "debug_bot": _debug_bot_aktif,
		"pos": POS_AWAL_NPC, "pos_dihantar": true,
		"lokasi": POS_AWAL_NPC, "nama": NAMA_NPC, "state": "angkasa",
		"rot": 0.0, "rot_visual": 0.0, "bergerak": false, "siap": true,
		"putus": false, "putus_masa": 0,
		"email": EMAIL_NPC, "masa_mula": Time.get_ticks_msec(),
		"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
		"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "alat": false},
		"vital_masa": 0.0, "drone": -1, "drone_cooldown": 0.0,
		"dalam_kapal": false, "aurora": 0, "peralatan": {},
		"id_lapisan_kawasan": 0,
		"mayat_id": 0, "mayat_masa": 0.0, "sarang_id": 0, "sarang_masa": 0.0,
		"ship_cooldown": 0.0, "kapal_id": 0,
	}
	var host := NpcPesaRef.new() as Node
	host.name = "NpcPesa"
	host.set("id_klien", id)
	_dunia.add_child(host)
	_npc_host = host
	if _npc_host != null and _npc_host.has_method("set_debug_path_on"):
		_npc_host.call("set_debug_path_on", _debug_bot_path_global)
	if _debug_bot_aktif and _npc_host != null and _npc_host.has_method("set_debug_bot"):
		_npc_host.call("set_debug_bot", true)
	print("[Server] NPC %s dihidupkan (id=%d)" % [NAMA_NPC, id])

## Salin keadaan NPC dunia ke rekod klien dalaman sebelum snapshot "world".
func _kemas_kini_npc() -> void:
	if _npc_host == null or not is_instance_valid(_npc_host) or _npc_id <= 0:
		return
	if not _klien.has(_npc_id):
		return
	var d: Dictionary = _npc_host.call("data_klien")
	var k: Dictionary = _klien[_npc_id]
	k["pos"] = d.get("pos", POS_AWAL_NPC)
	k["state"] = str(d.get("state", "angkasa"))
	k["rot"] = float(d.get("rot", 0.0))
	k["rot_visual"] = float(d.get("rot_visual", 0.0))
	k["bergerak"] = bool(d.get("bergerak", false))
	k["lombong"] = d.get("lombong", {})
	k["aurora"] = 0
	k["peralatan"] = {}
	k["dalam_kapal"] = false
	var lap := 0
	if _npc_host.has_method("pemain_npc"):
		var pn = _npc_host.call("pemain_npc")
		if pn != null and is_instance_valid(pn):
			lap = LapisanRef.id_dari_nod(pn)
	k["id_lapisan_kawasan"] = maxi(0, lap)
