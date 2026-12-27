extends Node

## Tenaga pemain: digunakan untuk bergerak di angkasa dan untuk drone menembak.

@export_group("Tenaga")
@export var max_energy: float = 100.0

@export_group("Penggunaan")
@export var kos_gerak_sesaat: float = 0.5   # tenaga dipakai setiap saat bergerak (sangat jimat)
@export var kos_tembakan: float = 6.0       # kos lalai jika drone tak tetapkan kos sendiri

@export_group("Pemulihan (Guna Solar)")
@export var pulih_sesaat: float = 0.1       # cas perlahan, macam panel solar
@export var masa_rehat: float = 1.0         # tunggu sebelum mula cas

var tenaga: float = 100.0
## Cheat mode: tenaga tidak berkurang (gerak/tembak) dan tidak dicas.
var tenaga_beku: bool = false
var _baki_rehat: float = 0.0
var kadar_cas_semasa: float = 0.0           # kadar cas sebenar, untuk paparan HUD
var _stesen_cas: Array[Node] = []           # Charging Station yang sedang mengecas
## Multiplayer: tenaga dimiliki server. Klien hanya papar nilai rasmi;
## consume lokal diminta ke server dan direkod sebagai hantu (papar terus).
## Mod ini ditetapkan oleh MultiplayerWorld untuk pemain tempatan sahaja.
var rangkaian := false
## Multiplayer: pelayan (server) yang mensimulasikan regen. Komponen klien
## tidak meregen sendiri; nilai datang dari mesej "vital" server.
var _regen_server := false
## Permintaan gerak yang belum disahkan server (batch 0.1 s).
var _permintaan_gerak := 0.0
var _masa_permintaan := 0.0
## Hantu consume lokal: {masa (ms), jenis, jumlah} -> dipadan dengan nilai server.
var _hantu: Array = []
## Guna jenis tembakan / gerak dikongsi juga oleh server (logik single player).
static func kos_gerak_lalai() -> float:
	return 0.5
static func kos_tembakan_lalai() -> float:
	return 6.0

func _ready() -> void:
	tenaga = max_energy
	kadar_cas_semasa = pulih_sesaat
	set_process(true)

func _process(delta: float) -> void:
	if tenaga_beku:
		kadar_cas_semasa = 0.0
		return
	kadar_cas_semasa = _kira_kadar_cas()
	if _regen_server:
		# Server yang simulasikan regen (multiplayer): klien tidak mengubah nilai.
		return
	if _baki_rehat > 0.0:
		_baki_rehat -= delta
		return
	if tenaga < max_energy:
		tenaga = minf(max_energy, tenaga + kadar_cas_semasa * delta)

## Langkah regen satu saat (sama untuk single player dan server).
## Pulang [tenaga_baru, baki_rehat_baru, kadar_cas].
func langkah_regenerasi(delta: float) -> Array:
	if tenaga_beku:
		return [tenaga, _baki_rehat, 0.0]
	var kadar: float = _kira_kadar_cas()
	var rehat: float = _baki_rehat
	if rehat > 0.0:
		rehat -= delta
		if rehat < 0.0:
			rehat = 0.0
		return [tenaga, rehat, kadar]
	if tenaga < max_energy:
		tenaga = minf(max_energy, tenaga + kadar * delta)
	return [tenaga, rehat, kadar]

## Tetapkan tenaga rasmi dari server (multiplayer).
func pakai_nilai_server(nilai: float) -> void:
	tenaga = clampf(nilai, 0.0, max_energy)

## Hantu consume lokal: pulang jumlah kos hantu yang belum dipadan.
func _jumlah_hantu(jenis: String, kini_ms: int) -> float:
	var jumlah: float = 0.0
	var i: int = _hantu.size() - 1
	while i >= 0:
		var h = _hantu[i]
		if kini_ms - int(h.get("masa", 0)) > 4000:
			_hantu.remove_at(i)
		elif str(h.get("jenis", "")) == jenis:
			jumlah += float(h.get("jumlah", 0.0))
		i -= 1
	return jumlah

func _tambah_hantu(jenis: String, jumlah: float) -> void:
	_hantu.append({"masa": Time.get_ticks_msec(), "jenis": jenis, "jumlah": jumlah})
	if _hantu.size() > 64:
		_hantu.pop_front()

## Server sahkan nilai tenaga: buang hantu yang sudah dipadan.
func padam_hantu() -> void:
	_hantu.clear()

## Kadar cas semasa: asas pulih_sesaat, atau lebih tinggi bila berada
## dalam julat Charging Station yang berkuasa.
func _kira_kadar_cas() -> float:
	var kadar: float = pulih_sesaat
	var j: int = _stesen_cas.size() - 1
	while j >= 0:
		var stesen = _stesen_cas[j]
		if not is_instance_valid(stesen):
			_stesen_cas.remove_at(j)
		else:
			var kadar_stesen: float = stesen.kadar_cas_semasa if ("kadar_cas_semasa" in stesen) else 0.0
			if kadar_stesen > 0.0:
				kadar = maxf(kadar, kadar_stesen)
		j -= 1
	return kadar

func daftar_stesen_cas(stesen: Node) -> void:
	if stesen == null or _stesen_cas.has(stesen):
		return
	_stesen_cas.append(stesen)

func nyahdaftar_stesen_cas(stesen: Node) -> void:
	_stesen_cas.erase(stesen)

func nisbah() -> float:
	if max_energy <= 0.0:
		return 0.0
	return clampf(tenaga / max_energy, 0.0, 1.0)

func ada_tenaga() -> bool:
	return tenaga > 0.0

## Panggil setiap frame semasa pemain bergerak.
func guna_gerak(delta: float, faktor: float = 1.0) -> void:
	if tenaga_beku:
		return
	if tenaga <= 0.0:
		return
	var f: float = clampf(faktor, 0.0, 1.0)
	if rangkaian:
		# Multiplayer: hantar permintaan gerak ke server (batch 0.1 s) dan
		# papar tolakan serta-merta. Server sahkan dengan formula yang sama.
		_permintaan_gerak += delta
		_masa_permintaan += delta
		if _masa_permintaan >= 0.1:
			var penghantar := get_tree().get_first_node_in_group("MultiplayerWorld")
			if penghantar != null and penghantar.has_method("hantar_vital"):
				penghantar.call("hantar_vital", {"aksi": "gerak", "delta": snappedf(_permintaan_gerak, 0.001)})
			_permintaan_gerak = 0.0
			_masa_permintaan = 0.0
		tenaga = maxf(0.0, tenaga - kos_gerak_sesaat * f * delta)
		_tambah_hantu("gerak", kos_gerak_sesaat * f * delta)
		_baki_rehat = masa_rehat
		return
	tenaga = maxf(0.0, tenaga - kos_gerak_sesaat * f * delta)
	_baki_rehat = masa_rehat

## Cuba bayar kos tembakan. Pulangkan true jika tembakan dibenarkan.
func guna_tembakan(kos: float = -1.0) -> bool:
	if tenaga_beku:
		return true
	var kos_sebenar: float = kos_tembakan if kos < 0.0 else kos
	if rangkaian:
		# Multiplayer: server sahkan tenaga; klien minta dan papar tolakan.
		var penghantar := get_tree().get_first_node_in_group("MultiplayerWorld")
		var dilulus = true
		if penghantar != null and penghantar.has_method("hantar_vital"):
			dilulus = bool(penghantar.call("hantar_vital", {"aksi": "tembakan", "kos": kos_sebenar}))
		if not dilulus:
			return false
		if tenaga < kos_sebenar:
			return false
		tenaga -= kos_sebenar
		_tambah_hantu("tembakan", kos_sebenar)
		_baki_rehat = masa_rehat
		return true
	if tenaga < kos_sebenar:
		return false
	tenaga -= kos_sebenar
	_baki_rehat = masa_rehat
	return true

func isi_penuh() -> void:
	tenaga = max_energy
	_baki_rehat = 0.0
