# ==========================================================
# FAIL: sfx.gd  (AUTOLOAD — nama singleton: Sfx)
# Semua bunyi dijana dalam kod: tiada fail aset, tiada import editor.
# Guna: Sfx.mainkan("tembakan", -7.0)
#
# Nota iPhone: Xogot/Godot guna sesi audio yang dihenyak oleh suis
# senyap (silent mode), jadi bunyi hanya keluar bila silent dimatikan.
# ==========================================================
extends Node

const KADAR: int = 22050
const PUNCAK: float = 32000.0
const BILANGAN_PEMAIN: int = 4  # supaya bunyi boleh bertindih
## Pool pemain 2D (bunyi berposisi). Dikitar semula; elak bina/queue_free setiap bunyi.
const BILANGAN_PEMAIN_2D: int = 24
## Bunyi melebihi jarak ini sudah hampir tidak kedengaran (max_distance 480).
## Bunyi dekat (<= 520 px) kekal dimainkan tanpa perubahan.
const JARAK_BUNYI_JAUH: float = 520.0
const KADAR_AMBIEN: int = 11025  # kadar aliran bunyi lama (tidak lagi dijana)
# Satu fail ambient tetap (4 minit) yang dimainkan sebagai gelung berterusan.
const FAIL_AMBIEN: String = "mix_loceng_gitar_loceng_piano_4min.mp3"
# Muzik lawan diselaraskan dengan ambien: ~-33 dB RMS dan puncak ~-25 dB
# apabila dimainkan pada ISIPADU_LAWAN (rujukan compare_ambient_lawan_sama).
const ISIPADU_LAWAN: float = -19.7
const ISIPADU_AMBIEN: float = -13.0
# Ambient -> muzik lawan kekal serta-merta. Muzik lawan -> ambient memudar
# keluar/masuk secara perlahan sepanjang 1.5 saat (SP & MP, termasuk logout).
const TEMPOH_LAWAN: float = 0.0
const MASA_FADE_LAWAN: float = 1.5
const MASA_FADE_AMBIEN: float = 1.5
const ISIPADU_SENYAP: float = -40.0
## Julat RMS efektif SFX (ambient -32.45 dB .. ambient + 6 dB = -26.45 dB).
## Sasaran diletak sedikit di dalam julat supaya ada margin keselamatan.
const RMS_EFEKTIF_MIN: float = -31.0
const RMS_EFEKTIF_MAX: float = -27.0
## Aras diminta lalai sebelum peralihan; dipetakan ke RMS_EFEKTIF_MIN/MAX.
const ISIPADU_DIMINTA_LAZIM: float = -6.0
## Nisbah sasaran pada aras lalai (-29 dB) berbanding ambient (-32.45 dB).
const ARAS_SASAR_LAZIM: float = -29.0
## Pelarasan tambahan (dB) untuk bunyi yang masih perlu diturunkan berbanding
## aras lamanya walaupun aras diminta sudah rendah.
const PEMBETULAN_ARAS: Dictionary = {
	"harvest_kapak_laju": -3.0,
	"roboh_siap": -1.0,
}
## Gain fail WAV semut semasa didaftar supaya puncaknya tidak 0 dB.
const GAIN_WAV_SEMUT: float = 0.35
## RMS sumber fail MP3 (diukur daripada audio terdekod) dan WAV semut asal.
const RMS_FAIL_MP3: Dictionary = {
	"mining_drill": -19.23,
	"dapat_item": -19.98,
	"harvest_kapak_laju": -24.78,
	"harvest_sekali": -17.22,
	"mati": -18.0,
	"craft_tekan": -27.07,
	"craft_progres": -31.26,
}
## Bunyi UI perabot craft (fail sebenar dalam audio/). Aras sasaran RMS efektif
## ditetapkan Wildan; bunyi tidak boleh lebih kuat daripada nilai ini.
const BUNYI_CRAFT_TEKAN: String = "craft_tekan"
const BUNYI_CRAFT_PROGRES: String = "craft_progres"
const ARAS_CRAFT_TEKAN: float = -27.1
const ARAS_CRAFT_PROGRES: float = -31.3
## Bunyi UI perabot Kitchen sahaja (fail WAV sebenar dalam audio/).
## One-shot kekal -28 dB. Gelung proses guna fail asal 3.0 saat yang
## diketatkan julat dinamiknya semasa dimuat dan diletak tepat pada had atas
## julat SFX (ambient + 6 dB = -26.45 dB).
const BUNYI_PERABOT_BUKA: String = "perabot_buka"
const BUNYI_PERABOT_TUTUP: String = "perabot_tutup"
const BUNYI_PERABOT_HALAMAN: String = "perabot_halaman"
const BUNYI_PERABOT_PROSES: String = "perabot_proses"
const ARAS_PERABOT_UI: float = -28.0
const ARAS_PERABOT_PROSES: float = -26.45
## Bunyi langkah pemain tempatan. Hanya dimainkan di klien tempatan, tidak
## pernah disiarkan kepada klien lain atau dimainkan di server.
const KUNCI_LANGKAH_PEMAIN: String = "langkah_pemain"
const JENIS_LANGKAH_BESI: String = "besi"
const JENIS_LANGKAH_PASIR: String = "pasir"
const NAMA_LANGKAH_BESI: String = "langkah_besi"
const NAMA_LANGKAH_PASIR: String = "langkah_pasir"
const PITCH_LANGKAH_MIN: float = 0.6
const PITCH_LANGKAH_MAX: float = 1.6
const ISIPADU_LANGKAH: float = 0.0
const RMS_SEMUT_ASAL: Dictionary = {
	"semut_idle": -25.70,
	"semut_serang": -16.40,
	"semut_luka": -19.24,
	"semut_mati": -19.42,
}
## Tetapan bunyi klien: dua bas berasingan supaya slider/On-Off tidak
## mengubah volume_db asal setiap pemain atau jarak bunyi.
const BUS_MUZIK: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
const FAIL_TETAPAN_AUDIO: String = "user://audio_settings.cfg"
const PERATUS_TENGAH: float = 100.0
const PERATUS_MIN: float = 0.0
const PERATUS_MAX: float = 200.0

var _pemain: Dictionary = {}
var _giliran: Dictionary = {}
## Kaunter panggilan main untuk ujian (tidak dipengaruhi modulo pool 4).
var _kira_main_ui: Dictionary = {}
var _aliran: Dictionary = {}
## Aliran khas gelung (loop) untuk bunyi berterusan (gerudi, kapak).
var _aliran_gelung: Dictionary = {}
## Pemain 2D khusus gelung, ikut kunci (cth. pemain/kapal yang sedang melombong).
var _gelung: Dictionary = {}
## Token pembatal untuk henti gelung bertangguh (elak potong bunyi ketukan).
var _gelung_batal: Dictionary = {}
## Pemain gelung bunyi progres craft (UI menu) dan pemilik aktifnya.
var _pemain_craft_progres: AudioStreamPlayer = null
var _pemilik_craft_progres: Object = null
## Pemain gelung bunyi proses perabot Kitchen dan pemilik aktifnya.
var _pemain_perabot_proses: AudioStreamPlayer = null
var _pemilik_perabot_proses: Object = null
var _pemain_2d: Array[AudioStreamPlayer2D] = []
var _giliran_2d: int = 0
var _audio_diputar: int = 0
var _audio_dilangkau_jauh: int = 0
var _ambien: AudioStreamPlayer = null
var _muzik_lawan: AudioStreamPlayer = null
var _tween_ambien: Tween = null
var _tween_lawan: Tween = null
## Keadaan logik muzik lawan (true = mob mengejar aktif); berbeza daripada
## _muzik_lawan.playing semasa fade keluar 1.5 saat.
var _lawan_aktif: bool = false
## RMS sumber (dBFS) setiap nama bunyi untuk pengimbangan aras automatik.
var _rms_sumber: Dictionary = {}
# Jam tempatan dan masa serangan mob terakhir (untuk muzik lawan).
var _jam: float = 0.0
var _masa_serangan: float = -1000.0
## Tetapan audio setempat klien (tidak disiarkan ke server).
var _muzik_nyala: bool = true
var _sfx_nyala: bool = true
var _muzik_peratus: float = PERATUS_TENGAH
var _sfx_peratus: float = PERATUS_TENGAH
## Nama bunyi yang diminta kod server tetapi sudah dimainkan klien secara
## eksplisit (kesan "lombong", "mayat_harvest", "ikan_mati_mula", dll.).
## Server set sementara di sekeliling panggilan singleplayer yang sepadan.
var jangan_siar_nama: Array = []
## Bunyi penghuni kecil biome yang masih dibina dan bergerak pada klien
## (benih dunia sama), jadi klien sudah memainkannya sendiri; server tidak siar
## supaya tiada bunyi berganda. Bunyi lebah/sarang TIDAK disenyapkan di sini:
## simulasi lebah/sarang hanya berjalan di server, jadi server yang siarkan
## bunyi itu kepada semua klien.
const BUNYI_BIOME_LOKAL: Dictionary = {
	"kumbang": true, "capung": true, "ngengat": true, "kutip": true,
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sediakan_bus_audio()
	muat_tetapan_audio()
	_sedia("tembakan")
	_sedia("lombong")
	_sedia("lendir")
	_sedia("letupan")
	_sedia("lendir_boss")
	_sedia("pecah")
	_sedia("bina")
	_sedia("baiki")
	_sedia("roboh")
	_sedia("bina_siap")
	_sedia("baiki_siap")
	_sedia("roboh_siap")
	_sedia("rancang_ok")
	_sedia("rancang_gagal")
	_sedia("retak")
	_sedia("menu_relau")
	_sedia("menu_fabrikasi")
	_sedia("menu_dapur")
	_sedia("menu_cas")
	_sedia("menu_solar")
	_sedia("menu_inverter")
	_sedia("menu_kajian")
	_sedia("menu_tutup")
	_sedia("klik")
	_sedia("lebah")
	_sedia("lebah_amaran")
	_sedia("lebah_sengat")
	_sedia("madu")
	_sedia("ratu")
	# Koloni Nila (sian sejuk, dengung tinggi dan pantas).
	_sedia("lebah_nila")
	_sedia("lebah_amaran_nila")
	_sedia("sengat_nila")
	_sedia("ratu_nila")
	# Koloni Magma (dengung rendah dan berat).
	_sedia("lebah_magma")
	_sedia("lebah_amaran_magma")
	_sedia("sengat_magma")
	_sedia("ratu_magma")
	# Penghuni kecil dan sumber biome.
	_sedia("kumbang")
	_sedia("capung")
	_sedia("ngengat")
	_sedia("kutip")
	_sedia("menu_buka")
	# Kilang angkasa: bunyi konsol dan enjin kapal kecil.
	_sedia("kapal_enjin")
	_sedia("kapal_tembak")
	# Bunyi butang sisi kapal: setiap ikon ada bunyi sendiri.
	_sedia("kapal_board")
	_sedia("kapal_unboard")
	_sedia("railgun_on")
	_sedia("railgun_off")
	_sedia("respawn")
	# Bunyi lembut animasi masuk objek (mob, meteorit, hiasan, harvest).
	_sedia("masuk_tanah")
	_sedia("masuk_terbang")
	_sedia("masuk_ikan")
	_sedia("masuk_semut")
	_sedia("masuk_meteor")
	_sedia("masuk_hias")
	_sedia("masuk_tuai")
	# Bunyi semut Koloni Ant (fail WAV sebenar dalam aset biome).
	_sedia_fail("semut_idle")
	_sedia_fail("semut_serang")
	_sedia_fail("semut_luka")
	_sedia_fail("semut_mati")
	# Bunyi fail sebenar: gerudi lombong, chime +1, kapak harvest.
	_sedia_fail_audio("mining_drill", "mining_drill_asal.mp3")
	_sedia_fail_audio("dapat_item", "dapat_item.mp3")
	_sedia_fail_audio("harvest_kapak_laju", "harvest_kapak_laju.mp3")
	_sedia_fail_audio("harvest_sekali", "harvest_sekali.mp3")
	# Bunyi pemain mati (fail sebenar, sekali sahaja setiap kematian).
	_sedia_fail_audio("mati", "bunyi_player_mati.mp3")
	# Bunyi UI perabot craft: tekan butang + gelung semasa bar kemajuan bergerak.
	_sedia_fail_audio(BUNYI_CRAFT_TEKAN, "bunyi_craft_tekan.mp3")
	_sedia_gelung_stream(BUNYI_CRAFT_PROGRES, "bunyi_craft_progres.wav")
	_rms_sumber[BUNYI_CRAFT_PROGRES] = float(RMS_FAIL_MP3.get(BUNYI_CRAFT_PROGRES, -31.26))
	# Bunyi UI perabot Kitchen (satu-shot + gelung proses 3.0 saat).
	_sedia_wav_audio(BUNYI_PERABOT_BUKA, "bunyi_perabot_buka_ui.wav")
	_sedia_wav_audio(BUNYI_PERABOT_TUTUP, "bunyi_perabot_tutup_ui.wav")
	_sedia_wav_audio(BUNYI_PERABOT_HALAMAN, "bunyi_perabot_next_page.wav")
	_sedia_gelung_stream(BUNYI_PERABOT_PROSES, "bunyi_perabot_process_panjang.wav")
	if _aliran_gelung.has(BUNYI_PERABOT_PROSES):
		_ketatkan_gelung_perabot_proses()
		_rekod_rms(BUNYI_PERABOT_PROSES, _aliran_gelung[BUNYI_PERABOT_PROSES])
	# Satu ketukan kapak bersih (satu-shot, bukan gelung) + gelung gerudi WAV
	# tanpa celah/padding; kapak tidak lagi menggunakan gelung.
	_sedia_wav_audio("harvest_kapak_ketuk", "harvest_kapak_ketuk.wav")
	_sedia_gelung_stream("mining_drill", "mining_drill_loop.wav")
	# Bunyi langkah pemain tempatan (loop fail sebenar; tiada siaran MP).
	_sedia_gelung_stream(NAMA_LANGKAH_BESI, "bunyi_step_besi_loop_laju.mp3")
	_sedia_gelung_stream(NAMA_LANGKAH_PASIR, "bunyi_step_pasir_loop.mp3")
	_aliran["teleport"] = _jana_teleport()
	_rekod_rms("teleport", _aliran["teleport"])
	_mula_ambien()
	_mula_muzik_lawan()

func _sediakan_bus_audio() -> void:
	for nama in [BUS_MUZIK, BUS_SFX]:
		if AudioServer.get_bus_index(nama) >= 0:
			continue
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, nama)
		AudioServer.set_bus_send(idx, &"Master")

func _peratus_ke_db(peratus: float) -> float:
	if peratus <= 0.0:
		return -80.0
	return linear_to_db(clampf(peratus, PERATUS_MIN, PERATUS_MAX) / 100.0)

func _terapkan_bus(nama: StringName, nyala: bool, peratus: float) -> void:
	var idx: int = AudioServer.get_bus_index(nama)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, _peratus_ke_db(peratus))
	AudioServer.set_bus_mute(idx, not nyala)

func _terapkan_tetapan_audio() -> void:
	_sediakan_bus_audio()
	_terapkan_bus(BUS_MUZIK, _muzik_nyala, _muzik_peratus)
	_terapkan_bus(BUS_SFX, _sfx_nyala, _sfx_peratus)

## Muat tetapan bunyi klien dari cakera dan terus pakai ke bas audio.
func muat_tetapan_audio() -> void:
	_muzik_nyala = true
	_sfx_nyala = true
	_muzik_peratus = PERATUS_TENGAH
	_sfx_peratus = PERATUS_TENGAH
	var cfg := ConfigFile.new()
	if cfg.load(FAIL_TETAPAN_AUDIO) == OK:
		_muzik_nyala = bool(cfg.get_value("sound", "ambient_music_on", true))
		_sfx_nyala = bool(cfg.get_value("sound", "sound_effects_on", true))
		_muzik_peratus = clampf(float(cfg.get_value("sound", "ambient_music_volume", PERATUS_TENGAH)), PERATUS_MIN, PERATUS_MAX)
		_sfx_peratus = clampf(float(cfg.get_value("sound", "sound_effects_volume", PERATUS_TENGAH)), PERATUS_MIN, PERATUS_MAX)
	_terapkan_tetapan_audio()

## Simpan tetapan bunyi klien setempat (bukan data server).
func simpan_tetapan_audio() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FAIL_TETAPAN_AUDIO)
	cfg.set_value("sound", "ambient_music_on", _muzik_nyala)
	cfg.set_value("sound", "sound_effects_on", _sfx_nyala)
	cfg.set_value("sound", "ambient_music_volume", _muzik_peratus)
	cfg.set_value("sound", "sound_effects_volume", _sfx_peratus)
	cfg.save(FAIL_TETAPAN_AUDIO)

func bus_muzik() -> StringName:
	return BUS_MUZIK

func bus_sfx() -> StringName:
	return BUS_SFX

func muzik_nyala() -> bool:
	return _muzik_nyala

func sfx_nyala() -> bool:
	return _sfx_nyala

func peratus_muzik() -> float:
	return _muzik_peratus

func peratus_sfx() -> float:
	return _sfx_peratus

func tetapkan_muzik_nyala(nyala: bool) -> void:
	_muzik_nyala = nyala
	_terapkan_tetapan_audio()
	simpan_tetapan_audio()

func tetapkan_sfx_nyala(nyala: bool) -> void:
	_sfx_nyala = nyala
	_terapkan_tetapan_audio()
	simpan_tetapan_audio()

func tetapkan_volum_muzik(peratus: float) -> void:
	_muzik_peratus = clampf(peratus, PERATUS_MIN, PERATUS_MAX)
	_terapkan_tetapan_audio()
	simpan_tetapan_audio()

func tetapkan_volum_sfx(peratus: float) -> void:
	_sfx_peratus = clampf(peratus, PERATUS_MIN, PERATUS_MAX)
	_terapkan_tetapan_audio()
	simpan_tetapan_audio()

# Pasang bunyi klik pada semua butang di bawah `akar`, termasuk butang yang
# dibina dalam kod. Panggil semula setiap kali senarai butang dibina semula.
func pasang_klik(akar: Node) -> void:
	for anak in akar.get_children():
		if anak is Button and not anak.pressed.is_connected(_bunyi_klik):
			anak.pressed.connect(_bunyi_klik)
		pasang_klik(anak)

func _bunyi_klik() -> void:
	mainkan("klik", -7.0)

## Pasang bunyi tekan perabot craft pada semua butang di bawah `akar`.
func pasang_klik_craft(akar: Node) -> void:
	for anak in akar.get_children():
		if anak is Button and not anak.pressed.is_connected(_bunyi_klik_craft):
			anak.pressed.connect(_bunyi_klik_craft)
		pasang_klik_craft(anak)

func _bunyi_klik_craft() -> void:
	mainkan_craft_tekan()

func _sedang_server_audio() -> bool:
	var nm := get_node_or_null("/root/NetworkManager")
	return nm != null and bool(nm.get("mod_server"))

## Pastikan pool bunyi UI craft wujud. Cache import yang basi atau gagal
## (contohnya selepas aset audio ditukar) boleh buat ResourceLoader.exists/load
## pulangkan null; dalam kes itu muat terus fail MP3 mentah dari audio/ supaya
## bunyi tekan dan ambil output tidak senyap walaupun fail asal ada.
func _pastikan_pool_bunyi_ui(nama: String, fail: String) -> void:
	if _pemain.has(nama) and not (_pemain[nama] as Array).is_empty():
		return
	var laluan: String = "res://audio/" + fail
	var stream: AudioStream = null
	if fail.to_lower().ends_with(".mp3") and FileAccess.file_exists(laluan):
		stream = AudioStreamMP3.load_from_file(laluan)
	if stream == null and ResourceLoader.exists(laluan):
		stream = load(laluan) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	_rms_sumber[nama] = float(RMS_FAIL_MP3.get(nama, -18.0))
	var senarai: Array = []
	for i in BILANGAN_PEMAIN:
		var pemain := AudioStreamPlayer.new()
		pemain.stream = stream
		pemain.process_mode = Node.PROCESS_MODE_ALWAYS
		pemain.bus = BUS_SFX
		add_child(pemain)
		senarai.append(pemain)
	_pemain[nama] = senarai
	_aliran[nama] = stream
	_giliran[nama] = 0

## Bilangan panggilan main UI untuk satu nama (kaunter ujian).
func bilangan_main_ui(nama: String) -> int:
	return int(_kira_main_ui.get(nama, 0))

## Bunyi tekan butang UI perabot craft: sekali, pemain tempatan sahaja.
func mainkan_craft_tekan() -> void:
	if _sedang_server_audio():
		return
	_pastikan_pool_bunyi_ui(BUNYI_CRAFT_TEKAN, "bunyi_craft_tekan.mp3")
	if not _pemain.has(BUNYI_CRAFT_TEKAN):
		return
	var senarai: Array = _pemain[BUNYI_CRAFT_TEKAN]
	if senarai.is_empty():
		return
	var idx: int = int(_giliran.get(BUNYI_CRAFT_TEKAN, 0))
	_giliran[BUNYI_CRAFT_TEKAN] = (idx + 1) % senarai.size()
	var pemain: AudioStreamPlayer = senarai[idx]
	pemain.volume_db = ARAS_CRAFT_TEKAN - rms_sumber_db(BUNYI_CRAFT_TEKAN)
	pemain.pitch_scale = 1.0
	pemain.play()
	_kira_main_ui[BUNYI_CRAFT_TEKAN] = int(_kira_main_ui.get(BUNYI_CRAFT_TEKAN, 0)) + 1

## Bunyi satu-shot UI perabot Kitchen: pemain tempatan sahaja (tiada siaran MP).
func _mainkan_perabot_ui(nama: String) -> void:
	if _sedang_server_audio():
		return
	if not _pemain.has(nama):
		return
	var senarai: Array = _pemain[nama]
	if senarai.is_empty():
		return
	var idx: int = int(_giliran.get(nama, 0))
	_giliran[nama] = (idx + 1) % senarai.size()
	var pemain: AudioStreamPlayer = senarai[idx]
	pemain.volume_db = ARAS_PERABOT_UI - rms_sumber_db(nama)
	pemain.pitch_scale = 1.0
	pemain.play()
	_kira_main_ui[nama] = int(_kira_main_ui.get(nama, 0)) + 1

func mainkan_perabot_buka() -> void:
	_mainkan_perabot_ui(BUNYI_PERABOT_BUKA)

func mainkan_perabot_tutup() -> void:
	_mainkan_perabot_ui(BUNYI_PERABOT_TUTUP)

func mainkan_perabot_halaman() -> void:
	_mainkan_perabot_ui(BUNYI_PERABOT_HALAMAN)

func _pemain_perabot_proses_audio() -> AudioStreamPlayer:
	if _pemain_perabot_proses == null or not is_instance_valid(_pemain_perabot_proses):
		_pemain_perabot_proses = AudioStreamPlayer.new()
		_pemain_perabot_proses.name = "PemainPerabotProses"
		_pemain_perabot_proses.process_mode = Node.PROCESS_MODE_ALWAYS
		_pemain_perabot_proses.bus = BUS_SFX
		add_child(_pemain_perabot_proses)
	return _pemain_perabot_proses

## Mula gelung bunyi proses perabot Kitchen untuk `pemilik` (menu terbuka).
## Pemain tempatan sahaja; tidak disiarkan ke klien lain.
## `ulang = true` memulakan semula gelung dari awal (unit baharu dalam batch);
## panggilan biasa setiap frame tidak me-restart gelung yang sedang bermain.
func mula_perabot_proses(pemilik: Node = null, ulang: bool = false) -> void:
	if _sedang_server_audio():
		return
	if not _aliran_gelung.has(BUNYI_PERABOT_PROSES):
		return
	if pemilik != null and _pemilik_perabot_proses != null \
			and is_instance_valid(_pemilik_perabot_proses) \
			and _pemilik_perabot_proses != pemilik:
		return
	_pemilik_perabot_proses = pemilik
	var p: AudioStreamPlayer = _pemain_perabot_proses_audio()
	var stream: AudioStream = _aliran_gelung[BUNYI_PERABOT_PROSES]
	var vol: float = ARAS_PERABOT_PROSES - rms_sumber_db(BUNYI_PERABOT_PROSES)
	if p.playing and not ulang:
		# Jangan tetapkan semula stream atau play() setiap frame; itu
		# me-restart gelung dan menyebabkan bunyi tersangkut.
		if not is_equal_approx(p.volume_db, vol):
			p.volume_db = vol
		if not is_equal_approx(p.pitch_scale, 1.0):
			p.pitch_scale = 1.0
		return
	if p.playing:
		p.stop()
	p.stream = stream
	p.volume_db = vol
	p.pitch_scale = 1.0
	p.play()

## Hentikan gelung bunyi proses perabot Kitchen. Bila `pemilik` diberi,
## hanya pemilik semasa yang boleh menghentikannya.
func henti_perabot_proses(pemilik: Node = null) -> void:
	if pemilik != null and _pemilik_perabot_proses != null \
			and _pemilik_perabot_proses != pemilik \
			and is_instance_valid(_pemilik_perabot_proses):
		return
	_pemilik_perabot_proses = null
	if _pemain_perabot_proses != null and is_instance_valid(_pemain_perabot_proses):
		if _pemain_perabot_proses.playing:
			_pemain_perabot_proses.stop()

## Ketatkan julat dinamik gelung proses Kitchen (fail dalam memori sahaja;
## fail WAV asal tidak diubah) dan kurangkan nada rendah yang hilang pada
## speaker kecil. Julat 100 ms asal (~12.5 dB) dimampatkan supaya bahagian
## lompang lebih kedengaran, kemudian puncak dinormalkan ke -3.1 dBFS supaya
## tiada clipping walaupun aras sasaran dinaikkan. Jika sumber tiada tenaga
## dalam jalur boleh dengar (contoh fail rosak yang hanya ada sub-bass <2 Hz
## dan nada 14.7 kHz), gelung proses boleh dengar dijana dalam memori dengan
## panjang dan kadar yang sama.
func _ketatkan_gelung_perabot_proses() -> void:
	var w := _aliran_gelung.get(BUNYI_PERABOT_PROSES) as AudioStreamWAV
	if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS:
		return
	var saluran: int = 2 if w.stereo else 1
	var bingkai: int = w.data.size() / (2 * saluran)
	if bingkai <= 0:
		return
	var sumber: Array = []
	for c in saluran:
		var a := PackedFloat32Array()
		a.resize(bingkai)
		for i in bingkai:
			a[i] = float(w.data.decode_s16((i * saluran + c) * 2)) / 32768.0
		sumber.append(a)
	# Semak kandungan jalur boleh dengar (300..3000 Hz). Fail asal yang hanya
	# ada sub-bass dan nada dekat Nyquist tiada tenaga di sini, jadi tidak akan
	# kedengaran pada speaker telefon walaupun aras dinaikkan.
	var lp_rendah: float = 0.0
	var lp_tinggi: float = 0.0
	var a_rendah: float = 1.0 - exp(-TAU * 300.0 / float(w.mix_rate))
	var a_tinggi: float = 1.0 - exp(-TAU * 3000.0 / float(w.mix_rate))
	var e_jalur: float = 0.0
	var e_semua: float = 0.0
	var arr_uji: PackedFloat32Array = sumber[0]
	for i in bingkai:
		var x: float = arr_uji[i]
		e_semua += x * x
		lp_rendah += a_rendah * (x - lp_rendah)
		lp_tinggi += a_tinggi * (x - lp_tinggi)
		var jalur: float = lp_tinggi - lp_rendah
		e_jalur += jalur * jalur
	if e_jalur < e_semua * 0.15:
		_jana_gelung_perabot_proses_boleh_dengar(w, bingkai, saluran)
		return
	# High-pass 220 Hz campur 0.25 low-pass: nada rendah dikurangkan, nada
	# pertengahan/tinggi dikekalkan untuk speaker phone. State dibawa dari
	# sampel akhir supaya gelung kekal tanpa jeda.
	var a_lp: float = 1.0 - exp(-TAU * 220.0 / float(w.mix_rate))
	for c in saluran:
		var arr: PackedFloat32Array = sumber[c]
		var lp: float = arr[bingkai - 1]
		for i in bingkai:
			var x: float = arr[i]
			lp += a_lp * (x - lp)
			arr[i] = (x - lp) + 0.25 * lp
		sumber[c] = arr
	# Envelope RMS setiap 50 ms (dikitar supaya hujung dan awal gelung sebati).
	var saiz_blok: int = maxi(1, int(round(float(w.mix_rate) * 0.05)))
	var bil_blok: int = maxi(1, int(ceil(float(bingkai) / float(saiz_blok))))
	var env := PackedFloat32Array()
	env.resize(bil_blok)
	for b in bil_blok:
		var mula: int = b * saiz_blok
		var akhir: int = mini(bingkai, mula + saiz_blok)
		var jum: float = 0.0
		for i in range(mula, akhir):
			var m: float = 0.0
			for c in saluran:
				m += (sumber[c] as PackedFloat32Array)[i]
			m /= float(saluran)
			jum += m * m
		env[b] = maxf(sqrt(jum / float(maxi(1, akhir - mula))), 0.0005)
	var purata: float = 0.0
	for b in bil_blok:
		purata += env[b]
	purata /= float(bil_blok)
	var gain_blok := PackedFloat32Array()
	gain_blok.resize(bil_blok)
	for b in bil_blok:
		var e_s: float = 0.0
		for d in range(-1, 2):
			e_s += env[(b + d + bil_blok) % bil_blok]
		e_s /= 3.0
		var g: float = pow(purata / maxf(e_s, 0.0005), 0.72)
		gain_blok[b] = clampf(g, 0.4, 2.8)
	var hasil: Array = []
	var puncak: float = 0.000001
	for c in saluran:
		var asal: PackedFloat32Array = sumber[c]
		var keluar := PackedFloat32Array()
		keluar.resize(bingkai)
		for i in bingkai:
			var pos_f: float = float(i) / float(saiz_blok)
			var b0: int = int(floor(pos_f)) % bil_blok
			var b1: int = (b0 + 1) % bil_blok
			var t: float = pos_f - floor(pos_f)
			var v: float = asal[i] * lerpf(gain_blok[b0], gain_blok[b1], t)
			keluar[i] = v
			puncak = maxf(puncak, absf(v))
		hasil.append(keluar)
	var skala: float = 0.7 / puncak
	var bait := PackedByteArray()
	bait.resize(w.data.size())
	for c in saluran:
		var arr: PackedFloat32Array = hasil[c]
		for i in bingkai:
			var v: int = clampi(int(roundf(arr[i] * skala * 32768.0)), -32768, 32767)
			bait.encode_s16((i * saluran + c) * 2, v)
	var baru := AudioStreamWAV.new()
	baru.format = AudioStreamWAV.FORMAT_16_BITS
	baru.mix_rate = w.mix_rate
	baru.stereo = w.stereo
	baru.loop_mode = AudioStreamWAV.LOOP_FORWARD
	baru.loop_begin = 0
	baru.loop_end = bingkai
	baru.data = bait
	_aliran_gelung[BUNYI_PERABOT_PROSES] = baru

## Gelung proses Kitchen gantian dalam memori untuk sumber yang tiada jalur
## boleh dengar: hum perabot 360..960 Hz + desis berjalur 300..2500 Hz,
## panjang dan kadar sama dengan sumber, sambungan gelung dipudarkan.
func _jana_gelung_perabot_proses_boleh_dengar(w: AudioStreamWAV, bingkai: int, saluran: int) -> void:
	var kadar: float = float(w.mix_rate)
	var pudar: int = maxi(1, int(round(kadar * 0.15)))
	var jumlah: int = bingkai + pudar
	var lp_rendah: float = 0.0
	var lp_tinggi: float = 0.0
	var a_rendah: float = 1.0 - exp(-TAU * 300.0 / kadar)
	var a_tinggi: float = 1.0 - exp(-TAU * 2500.0 / kadar)
	var hingar := PackedFloat32Array()
	hingar.resize(jumlah)
	var benih: int = 0x1A2B3C4D
	for i in jumlah:
		benih = benih ^ ((benih << 13) & 0xFFFFFFFF)
		benih &= 0xFFFFFFFF
		benih = benih ^ (benih >> 17)
		benih = benih ^ ((benih << 5) & 0xFFFFFFFF)
		benih &= 0xFFFFFFFF
		var raw: float = float(benih) / 2147483647.5 - 1.0
		lp_rendah += a_rendah * (raw - lp_rendah)
		lp_tinggi += a_tinggi * (raw - lp_tinggi)
		hingar[i] = lp_tinggi - lp_rendah
	var desis := PackedFloat32Array()
	desis.resize(bingkai)
	var jum_desis: float = 0.0
	for i in bingkai:
		var n: float = hingar[i]
		if i < pudar:
			var t: float = float(i) / float(pudar)
			n = hingar[i] * t + hingar[bingkai + i] * (1.0 - t)
		desis[i] = n
		jum_desis += n * n
	var skala_desis: float = 0.10 / maxf(sqrt(jum_desis / float(maxi(1, bingkai))), 0.000001)
	var campuran := PackedFloat32Array()
	campuran.resize(bingkai)
	var puncak: float = 0.000001
	for i in bingkai:
		var t: float = float(i) / kadar
		var hum: float = 0.22 * sin(TAU * 360.0 * t) \
			+ 0.16 * sin(TAU * 480.0 * t + 0.7) \
			+ 0.11 * sin(TAU * 720.0 * t + 1.3) \
			+ 0.07 * sin(TAU * 960.0 * t + 2.1)
		var env: float = 1.0 - 0.10 * sin(TAU * 1.0 * t) - 0.06 * sin(TAU * 2.0 * t + 0.8)
		var v: float = (hum + desis[i] * skala_desis) * env
		campuran[i] = v
		puncak = maxf(puncak, absf(v))
	var skala: float = 0.7 / puncak
	var bait := PackedByteArray()
	bait.resize(w.data.size())
	for c in saluran:
		for i in bingkai:
			var v: int = clampi(int(roundf(campuran[i] * skala * 32768.0)), -32768, 32767)
			bait.encode_s16((i * saluran + c) * 2, v)
	var baru := AudioStreamWAV.new()
	baru.format = AudioStreamWAV.FORMAT_16_BITS
	baru.mix_rate = w.mix_rate
	baru.stereo = w.stereo
	baru.loop_mode = AudioStreamWAV.LOOP_FORWARD
	baru.loop_begin = 0
	baru.loop_end = bingkai
	baru.data = bait
	_aliran_gelung[BUNYI_PERABOT_PROSES] = baru

## Untuk ujian: benar bila gelung proses perabot Kitchen sedang bermain.
func perabot_proses_aktif() -> bool:
	return _pemain_perabot_proses != null and is_instance_valid(_pemain_perabot_proses) \
		and _pemain_perabot_proses.playing

func _proses_perabot_proses() -> void:
	if _pemain_perabot_proses == null or not is_instance_valid(_pemain_perabot_proses):
		return
	if _pemilik_perabot_proses != null and not is_instance_valid(_pemilik_perabot_proses):
		_pemilik_perabot_proses = null
		if _pemain_perabot_proses.playing:
			_pemain_perabot_proses.stop()

## Bunyi ambil hasil output craft: pemain tempatan sahaja (tiada siaran MP).
func mainkan_dapat_item_ui() -> void:
	if _sedang_server_audio():
		return
	_pastikan_pool_bunyi_ui("dapat_item", "dapat_item.mp3")
	if not _pemain.has("dapat_item"):
		return
	var senarai: Array = _pemain["dapat_item"]
	if senarai.is_empty():
		return
	var idx: int = int(_giliran.get("dapat_item", 0))
	_giliran["dapat_item"] = (idx + 1) % senarai.size()
	var pemain: AudioStreamPlayer = senarai[idx]
	pemain.volume_db = isipadu_terlaras("dapat_item", -4.0)
	pemain.pitch_scale = 1.0
	pemain.play()
	_kira_main_ui["dapat_item"] = int(_kira_main_ui.get("dapat_item", 0)) + 1

func _pemain_progres_audio() -> AudioStreamPlayer:
	if _pemain_craft_progres == null or not is_instance_valid(_pemain_craft_progres):
		_pemain_craft_progres = AudioStreamPlayer.new()
		_pemain_craft_progres.name = "PemainCraftProgres"
		_pemain_craft_progres.process_mode = Node.PROCESS_MODE_ALWAYS
		_pemain_craft_progres.bus = BUS_SFX
		add_child(_pemain_craft_progres)
	return _pemain_craft_progres

## Mula gelung bunyi progres craft untuk `pemilik` (menu yang terbuka).
## Pemain tempatan sahaja; tidak disiarkan ke klien lain.
func mula_craft_progres(pemilik: Node = null) -> void:
	if _sedang_server_audio():
		return
	if not _aliran_gelung.has(BUNYI_CRAFT_PROGRES):
		return
	if pemilik != null and _pemilik_craft_progres != null \
			and is_instance_valid(_pemilik_craft_progres) \
			and _pemilik_craft_progres != pemilik:
		return
	_pemilik_craft_progres = pemilik
	var p: AudioStreamPlayer = _pemain_progres_audio()
	var stream: AudioStream = _aliran_gelung[BUNYI_CRAFT_PROGRES]
	var vol: float = ARAS_CRAFT_PROGRES - rms_sumber_db(BUNYI_CRAFT_PROGRES)
	if p.playing:
		# Jangan tetapkan semula stream atau play() setiap frame; itu
		# me-restart gelung dan menyebabkan bunyi tersangkut.
		if not is_equal_approx(p.volume_db, vol):
			p.volume_db = vol
		if not is_equal_approx(p.pitch_scale, 1.0):
			p.pitch_scale = 1.0
		return
	p.stream = stream
	p.volume_db = vol
	p.pitch_scale = 1.0
	p.play()

## Hentikan gelung bunyi progres craft. Bila `pemilik` diberi, hanya pemilik
## semasa yang boleh menghentikannya (pemilik sudah dibuang pun dihentikan).
func henti_craft_progres(pemilik: Node = null) -> void:
	if pemilik != null and _pemilik_craft_progres != null \
			and _pemilik_craft_progres != pemilik \
			and is_instance_valid(_pemilik_craft_progres):
		return
	_pemilik_craft_progres = null
	if _pemain_craft_progres != null and is_instance_valid(_pemain_craft_progres):
		if _pemain_craft_progres.playing:
			_pemain_craft_progres.stop()

## Untuk ujian: benar bila gelung progres craft sedang bermain.
func craft_progres_aktif() -> bool:
	return _pemain_craft_progres != null and is_instance_valid(_pemain_craft_progres) \
		and _pemain_craft_progres.playing

func _proses_craft_progres() -> void:
	if _pemain_craft_progres == null or not is_instance_valid(_pemain_craft_progres):
		return
	if _pemilik_craft_progres != null and not is_instance_valid(_pemilik_craft_progres):
		_henti_craft_progres_paksa()

func _henti_craft_progres_paksa() -> void:
	_pemilik_craft_progres = null
	if _pemain_craft_progres != null and is_instance_valid(_pemain_craft_progres):
		if _pemain_craft_progres.playing:
			_pemain_craft_progres.stop()

func mainkan(nama: String, isipadu_db: float = -6.0, pic: float = 1.0) -> void:
	if not _pemain.has(nama):
		return
	# Hantar aras asal kepada klien; setiap klien mengimbang sekali sahaja.
	if _siar_server(nama, Vector2.ZERO, isipadu_db, pic, false):
		return
	var vol := isipadu_terlaras(nama, isipadu_db)
	var senarai: Array = _pemain[nama]
	if senarai.is_empty():
		return
	var idx: int = _giliran[nama]
	_giliran[nama] = (idx + 1) % senarai.size()
	var pemain: AudioStreamPlayer = senarai[idx]
	pemain.volume_db = vol
	pemain.pitch_scale = pic * randf_range(0.94, 1.06)
	pemain.play()


## Posisi pendengar audio (pemain tempatan atau pusat kamera).
func _pos_pendengar_audio() -> Variant:
	if not is_inside_tree():
		return null
	var p := get_tree().get_first_node_in_group("Player") as Node2D
	if is_instance_valid(p):
		return p.global_position
	var kam := get_viewport().get_camera_2d()
	if kam != null:
		return kam.get_screen_center_position()
	return null

func _dapat_pemain_2d() -> AudioStreamPlayer2D:
	for pemain in _pemain_2d:
		if is_instance_valid(pemain) and not pemain.playing:
			return pemain
	if _pemain_2d.size() < BILANGAN_PEMAIN_2D:
		var baharu := AudioStreamPlayer2D.new()
		baharu.max_distance = 480.0
		baharu.attenuation = 1.2
		baharu.process_mode = Node.PROCESS_MODE_ALWAYS
		baharu.bus = BUS_SFX
		add_child(baharu)
		_pemain_2d.append(baharu)
		return baharu
	var idx := _giliran_2d % _pemain_2d.size()
	_giliran_2d += 1
	return _pemain_2d[idx]

# SFX aksi dimainkan dari kedudukan sumber supaya bunyi jauh semakin perlahan.
func mainkan_di(nama: String, posisi: Vector2, isipadu_db: float = -6.0,
		pic: float = 1.0) -> void:
	if not _aliran.has(nama):
		return
	if _siar_server(nama, posisi, isipadu_db, pic, true):
		return
	var vol := isipadu_terlaras(nama, isipadu_db)
	var pendengar = _pos_pendengar_audio()
	if pendengar != null and posisi.distance_squared_to(pendengar) > JARAK_BUNYI_JAUH * JARAK_BUNYI_JAUH:
		_audio_dilangkau_jauh += 1
		return
	var pemain := _dapat_pemain_2d()
	pemain.stream = _aliran[nama]
	pemain.volume_db = vol
	pemain.pitch_scale = pic * randf_range(0.94, 1.06)
	pemain.global_position = posisi
	pemain.play()
	_audio_diputar += 1

## RMS sumber (dBFS) bagi satu bunyi; 0.0 jika tidak direkod.
func rms_sumber_db(nama: String) -> float:
	return float(_rms_sumber.get(nama, 0.0))

## Isipadu akhir untuk satu SFX supaya RMS efektifnya berada dalam julat
## ambient .. ambient + 6 dB. Perbezaan isipadu yang diminta dikekalkan
## sebanyak mungkin, kemudian dihadkan pada RMS_EFEKTIF_MIN/MAX.
func isipadu_terlaras(nama: String, isipadu_db: float) -> float:
	if not _rms_sumber.has(nama):
		return isipadu_db
	var rms := float(_rms_sumber[nama])
	var sasaran := ARAS_SASAR_LAZIM + (isipadu_db - ISIPADU_DIMINTA_LAZIM) + float(PEMBETULAN_ARAS.get(nama, 0.0))
	sasaran = clampf(sasaran, RMS_EFEKTIF_MIN, RMS_EFEKTIF_MAX)
	return sasaran - rms

## RMS efektif (dB) yang akan didengar pada aras diminta selepas imbangan.
func rms_berkesan_db(nama: String, isipadu_db: float = -6.0) -> float:
	return rms_sumber_db(nama) + isipadu_terlaras(nama, isipadu_db)

## Kaunter untuk ujian audio (tiada kesan gameplay).
func metrik_audio() -> Dictionary:
	return {"pool": _pemain_2d.size(), "diputar": _audio_diputar,
		"dilangkau_jauh": _audio_dilangkau_jauh}

## Mula atau kemas kini bunyi gelung berposisi (cth. gerudi lombong).
## `ulang = true` memulakan semula gelung dari awal (segerak ketukan baharu).
func mula_gelung(kunci: String, nama: String, posisi: Vector2,
		isipadu_db: float = -5.0, pic: float = 1.0, ulang: bool = false) -> void:
	if not _aliran_gelung.has(nama):
		return
	var vol := isipadu_terlaras(nama, isipadu_db)
	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and bool(nm.get("mod_server")):
		return
	_gelung_batal[kunci] = int(_gelung_batal.get(kunci, 0)) + 1
	var ent = _gelung.get(kunci)
	var pemain: AudioStreamPlayer2D = null
	if ent is Dictionary and is_instance_valid(ent.get("pemain")):
		pemain = ent.get("pemain")
	if pemain == null:
		pemain = AudioStreamPlayer2D.new()
		pemain.max_distance = 480.0
		pemain.attenuation = 1.2
		pemain.process_mode = Node.PROCESS_MODE_ALWAYS
		pemain.bus = BUS_SFX
		add_child(pemain)
		_gelung[kunci] = {"pemain": pemain, "nama": nama}
	else:
		_gelung[kunci]["nama"] = nama
	pemain.stream = _aliran_gelung[nama]
	pemain.volume_db = vol
	pemain.pitch_scale = pic
	pemain.global_position = posisi
	if ulang and pemain.playing:
		pemain.stop()
		pemain.play(0.0)
	elif not pemain.playing:
		pemain.play()

## Kemas kini kedudukan bunyi gelung yang sedang bermain.
func kemas_kini_gelung(kunci: String, posisi: Vector2) -> void:
	var ent = _gelung.get(kunci)
	if not (ent is Dictionary):
		return
	var pemain = ent.get("pemain")
	if is_instance_valid(pemain):
		pemain.global_position = posisi

## Hentikan gelung. `tangguh` memberi masa pendek supaya ketukan terakhir
## sempat selesai sebelum bunyi dipotong.
func henti_gelung(kunci: String, tangguh: float = 0.0) -> void:
	var ent = _gelung.get(kunci)
	if not (ent is Dictionary):
		return
	var token: int = int(_gelung_batal.get(kunci, 0)) + 1
	_gelung_batal[kunci] = token
	if tangguh <= 0.0:
		var pemain = ent.get("pemain")
		if is_instance_valid(pemain):
			pemain.stop()
		return
	if not is_inside_tree():
		return
	get_tree().create_timer(tangguh).timeout.connect(func() -> void:
		if int(_gelung_batal.get(kunci, 0)) != token:
			return
		var e = _gelung.get(kunci)
		if e is Dictionary:
			var p = e.get("pemain")
			if is_instance_valid(p):
				p.stop()
	)

## Untuk ujian: benar bila gelung bagi kunci sedang bermain.
func gelung_aktif(kunci: String) -> bool:
	var ent = _gelung.get(kunci)
	if not (ent is Dictionary):
		return false
	var pemain = ent.get("pemain")
	return is_instance_valid(pemain) and bool(pemain.playing)

## Main atau kemas kini gelung langkah pemain tempatan. `jenis` ialah
## "besi" (lantai besi base) atau "pasir" (asteroid/pulau/tanah lain).
## `pic` dihadkan antara 0.6x dan 1.6x mengikut kelajuan pemain.
## Bunyi ini tidak disiarkan kepada klien lain dan tidak dimainkan di server.
func mula_langkah(jenis: String, pic: float = 1.0) -> void:
	var nama := ""
	if jenis == JENIS_LANGKAH_BESI:
		nama = NAMA_LANGKAH_BESI
	elif jenis == JENIS_LANGKAH_PASIR:
		nama = NAMA_LANGKAH_PASIR
	else:
		return
	if not _aliran_gelung.has(nama):
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and bool(nm.get("mod_server")):
		return
	var vol := isipadu_terlaras(nama, ISIPADU_LANGKAH)
	var pic_mahu: float = clampf(pic, PITCH_LANGKAH_MIN, PITCH_LANGKAH_MAX)
	var pemain: AudioStreamPlayer = null
	var ent = _gelung.get(KUNCI_LANGKAH_PEMAIN)
	if ent is Dictionary and ent.get("pemain") is AudioStreamPlayer and is_instance_valid(ent.get("pemain")):
		pemain = ent.get("pemain") as AudioStreamPlayer
	if pemain == null:
		pemain = AudioStreamPlayer.new()
		pemain.name = "PemainLangkah"
		pemain.process_mode = Node.PROCESS_MODE_ALWAYS
		pemain.bus = BUS_SFX
		add_child(pemain)
		_gelung[KUNCI_LANGKAH_PEMAIN] = {"pemain": pemain, "nama": nama}
		pemain.stream = _aliran_gelung[nama]
		pemain.volume_db = vol
		pemain.pitch_scale = pic_mahu
		pemain.play()
		return
	if str(_gelung[KUNCI_LANGKAH_PEMAIN].get("nama", "")) != nama or pemain.stream != _aliran_gelung[nama]:
		# Tukar permukaan sahaja: tukar stream dan mula semula sekali.
		pemain.stop()
		_gelung[KUNCI_LANGKAH_PEMAIN]["nama"] = nama
		pemain.stream = _aliran_gelung[nama]
		pemain.volume_db = vol
		pemain.pitch_scale = pic_mahu
		pemain.play()
		return
	# Permukaan sama: JANGAN tetapkan semula `stream` atau `play()` setiap
	# frame. Itu akan me-restart loop dan menyebabkan bunyi tersangkut.
	if not is_equal_approx(pemain.volume_db, vol):
		pemain.volume_db = vol
	if absf(pemain.pitch_scale - pic_mahu) > 0.001:
		pemain.pitch_scale = pic_mahu
	if not pemain.playing:
		pemain.play()

## Hentikan gelung langkah pemain tempatan serta-merta.
func henti_langkah() -> void:
	var ent = _gelung.get(KUNCI_LANGKAH_PEMAIN)
	if not (ent is Dictionary):
		return
	var pemain = ent.get("pemain")
	if is_instance_valid(pemain) and bool(pemain.playing):
		pemain.stop()

## Untuk ujian: benar bila gelung langkah sedang bermain.
func langkah_aktif() -> bool:
	return gelung_aktif(KUNCI_LANGKAH_PEMAIN)

## Untuk ujian: nama aliran langkah yang sedang aktif ("" jika tiada).
func nama_langkah_aktif() -> String:
	var ent = _gelung.get(KUNCI_LANGKAH_PEMAIN)
	if not (ent is Dictionary) or not langkah_aktif():
		return ""
	return str(ent.get("nama", ""))

## Untuk ujian: pitch semasa gelung langkah (1.0 jika tiada pemain).
func pitch_langkah() -> float:
	var ent = _gelung.get(KUNCI_LANGKAH_PEMAIN)
	if ent is Dictionary and ent.get("pemain") is AudioStreamPlayer and is_instance_valid(ent.get("pemain")):
		return (ent.get("pemain") as AudioStreamPlayer).pitch_scale
	return 1.0

## Mod server: bunyi dihantar kepada klien sebagai kesan "bunyi" dan tidak
## dimainkan di server headless. Pulangkan true bila bunyi dikendalikan server.
func _siar_server(nama: String, posisi: Vector2, isipadu_db: float, pic: float,
		ada_posisi: bool) -> bool:
	var nm := get_node_or_null("/root/NetworkManager")
	if nm == null or not bool(nm.get("mod_server")):
		return false
	if BUNYI_BIOME_LOKAL.has(nama) or jangan_siar_nama.has(nama):
		return true
	if not is_inside_tree():
		return true
	var server := get_tree().get_first_node_in_group("ServerUtama")
	if server != null and server.has_method("siar_bunyi"):
		server.call("siar_bunyi", nama, posisi, isipadu_db, pic, ada_posisi)
	return true

# ---- Ambien ruang angkasa --------------------------------------------
# Masuk kawasan AquaHusk tidak menukar ambien lagi; muzik kawasan itu kini
# dipakai sebagai muzik lawan (lihat muzik_lawan()).

func _ambien_semasa() -> AudioStreamPlayer:
	return _ambien

func _tukar_ambien(sasaran: AudioStreamPlayer, masa: float) -> void:
	if _tween_ambien != null and _tween_ambien.is_valid():
		_tween_ambien.kill()
	if _ambien == null:
		return
	if masa <= 0.0:
		# Peralihan serta-merta: tiada tween langsung.
		if sasaran == null:
			_ambien.volume_db = -40.0
			return
		_ambien.volume_db = ISIPADU_AMBIEN
		if not _ambien.playing:
			_ambien.play()
		return
	if sasaran == null:
		_tween_ambien = create_tween()
		_tween_ambien.tween_property(_ambien, "volume_db", -40.0, masa)
		return
	_ambien.volume_db = -40.0
	if not _ambien.playing:
		_ambien.play()
	_tween_ambien = create_tween()
	_tween_ambien.tween_property(_ambien, "volume_db", ISIPADU_AMBIEN, masa)

## Muzik lawan: masuk serta-merta bila mob aggressive menyerang pemain.
## Bila lawan hilang, muzik lawan fade keluar dan ambient fade masuk bersama
## sepanjang MASA_FADE_LAWAN / MASA_FADE_AMBIEN (SP & MP).
func muzik_lawan(nyala: bool) -> void:
	if _muzik_lawan == null:
		return
	if nyala:
		# Ambient -> lawan: serta-merta, tiada fade.
		_lawan_aktif = true
		if _tween_lawan != null and _tween_lawan.is_valid():
			_tween_lawan.kill()
		_tween_lawan = null
		_muzik_lawan.volume_db = ISIPADU_LAWAN
		if not _muzik_lawan.playing:
			_muzik_lawan.play()
		_tukar_ambien(null, 0.0)
	else:
		# Sudah dalam proses fade keluar: jangan mula semula.
		if not _lawan_aktif and _tween_lawan != null and _tween_lawan.is_valid():
			return
		_lawan_aktif = false
		if _muzik_lawan.playing:
			if _tween_lawan != null and _tween_lawan.is_valid():
				_tween_lawan.kill()
			_tween_lawan = create_tween()
			_tween_lawan.tween_property(_muzik_lawan, "volume_db", ISIPADU_SENYAP, MASA_FADE_LAWAN)
			_tween_lawan.tween_callback(_selesai_fade_lawan)
			_tukar_ambien(_ambien, MASA_FADE_AMBIEN)
		else:
			_muzik_lawan.volume_db = ISIPADU_LAWAN

func _selesai_fade_lawan() -> void:
	_tween_lawan = null
	if _lawan_aktif or _muzik_lawan == null:
		return
	if _muzik_lawan.playing:
		_muzik_lawan.stop()
	_muzik_lawan.volume_db = ISIPADU_LAWAN

## Hentikan muzik lawan dan reset pemasa. Dipanggil bila keluar MP, putus
## sambungan atau sesi MP dibersihkan. Peralihan ke ambient kekal fade 1.5 s.
func hentikan_muzik_lawan() -> void:
	_masa_serangan = -1000.0
	muzik_lawan(false)

# Muzik lawan dikawal senarai pusat JenisMob.KUMPULAN_MENGEJAR: mob
# aggressive masuk senarai ini sebaik mula mengejar pemain, sebelum ia
# menyentuh atau mencederakan pemain. Mob passive/neutral tidak masuk.
func _process(delta: float) -> void:
	_jam += delta
	_proses_craft_progres()
	_proses_perabot_proses()
	if _muzik_lawan == null or not is_inside_tree():
		return
	var ada_mengejar: bool = not get_tree().get_nodes_in_group(JenisMob.KUMPULAN_MENGEJAR).is_empty()
	if ada_mengejar:
		_masa_serangan = _jam
		if not _lawan_aktif:
			muzik_lawan(true)
	elif _lawan_aktif:
		# Tiada lagi mob mengejar: muzik lawan fade keluar, ambien fade masuk.
		muzik_lawan(false)

func _mula_muzik_lawan() -> void:
	# Versi perlahan muzik kawasan AquaHusk kini dipakai sebagai muzik lawan.
	var stream := _jana_kawasan_bos()
	if stream == null:
		return
	_muzik_lawan = AudioStreamPlayer.new()
	_muzik_lawan.stream = stream
	_muzik_lawan.volume_db = ISIPADU_LAWAN
	_muzik_lawan.process_mode = Node.PROCESS_MODE_ALWAYS
	_muzik_lawan.bus = BUS_MUZIK
	add_child(_muzik_lawan)

func ambien_aktif(nyala: bool) -> void:
	var p := _ambien_semasa()
	if p == null:
		return
	if nyala:
		p.play()
	else:
		p.stop()

func isipadu_ambien(db: float) -> void:
	var p := _ambien_semasa()
	if p:
		p.volume_db = db

func _mula_ambien() -> void:
	var stream := _muat_gelung_audio(FAIL_AMBIEN)
	if stream == null:
		return
	_ambien = AudioStreamPlayer.new()
	_ambien.stream = stream
	_ambien.volume_db = ISIPADU_AMBIEN
	_ambien.process_mode = Node.PROCESS_MODE_ALWAYS
	_ambien.bus = BUS_MUZIK
	add_child(_ambien)
	_ambien.play()

# ---- Peralatan bunyi -------------------------------------------------

## RMS (dBFS) aliran WAV 16-bit PCM, dikira terus daripada sampel.
func _rms_db_wav16(w: AudioStreamWAV) -> float:
	var d: PackedByteArray = w.data
	var n: int = d.size() / 2
	if n <= 0:
		return 0.0
	var jumlah: float = 0.0
	for i in n:
		var v: float = float(d.decode_s16(i * 2)) / 32768.0
		jumlah += v * v
	return 10.0 * log(maxf(jumlah / float(n), 0.000000000001)) / log(10.0)

func _rekod_rms(nama: String, stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		if w.format == AudioStreamWAV.FORMAT_16_BITS:
			_rms_sumber[nama] = _rms_db_wav16(w)
			return
	if RMS_FAIL_MP3.has(nama):
		_rms_sumber[nama] = float(RMS_FAIL_MP3[nama])
	elif RMS_SEMUT_ASAL.has(nama):
		_rms_sumber[nama] = float(RMS_SEMUT_ASAL[nama])

func _sedia(nama: String) -> void:
	var stream := _jana(nama)
	if stream == null:
		return
	_rekod_rms(nama, stream)
	var senarai: Array = []
	for i in BILANGAN_PEMAIN:
		var pemain := AudioStreamPlayer.new()
		pemain.stream = stream
		pemain.process_mode = Node.PROCESS_MODE_ALWAYS
		pemain.bus = BUS_SFX
		add_child(pemain)
		senarai.append(pemain)
	_pemain[nama] = senarai
	_aliran[nama] = stream
	_giliran[nama] = 0

# Daftar bunyi satu tembakan daripada fail MP3 dalam folder audio/.
func _sedia_fail_audio(nama: String, fail: String) -> void:
	var laluan: String = "res://audio/" + fail
	if not ResourceLoader.exists(laluan):
		push_warning("Sfx: fail bunyi tiada - " + laluan)
		return
	var stream := load(laluan) as AudioStream
	if stream == null:
		return
	# RMS fail MP3 diukur daripada audio terdekod (tidak boleh baca PCM terus).
	_rms_sumber[nama] = float(RMS_FAIL_MP3.get(nama, -18.0))
	var senarai: Array = []
	for i in BILANGAN_PEMAIN:
		var pemain := AudioStreamPlayer.new()
		pemain.stream = stream
		pemain.process_mode = Node.PROCESS_MODE_ALWAYS
		pemain.bus = BUS_SFX
		add_child(pemain)
		senarai.append(pemain)
	_pemain[nama] = senarai
	_aliran[nama] = stream
	_giliran[nama] = 0

## Daftar bunyi satu tembakan daripada fail WAV dalam folder audio/.
## PCM dibaca terus dari cakera supaya tiada padding codec.
func _sedia_wav_audio(nama: String, fail: String) -> void:
	var laluan: String = "res://audio/" + fail
	var stream: AudioStream = null
	if FileAccess.file_exists(laluan):
		stream = AudioStreamWAV.load_from_file(laluan)
	if stream == null and ResourceLoader.exists(laluan):
		stream = load(laluan) as AudioStream
	if stream == null:
		push_warning("Sfx: fail bunyi WAV tiada - " + laluan)
		return
	if stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	if stream.resource_path == "":
		stream.take_over_path(laluan)
	_rekod_rms(nama, stream)
	var senarai: Array = []
	for i in BILANGAN_PEMAIN:
		var pemain := AudioStreamPlayer.new()
		pemain.stream = stream
		pemain.process_mode = Node.PROCESS_MODE_ALWAYS
		pemain.bus = BUS_SFX
		add_child(pemain)
		senarai.append(pemain)
	_pemain[nama] = senarai
	_aliran[nama] = stream
	_giliran[nama] = 0

## Turunkan gain WAV 16-bit dengan menulis semula sampel (bukan sekadar
## volume pemain), supaya puncak aliran tidak kekal 0 dB.
func _skala_gain_wav(w: AudioStreamWAV, gain: float) -> AudioStreamWAV:
	var d: PackedByteArray = w.data.duplicate()
	var n: int = d.size() / 2
	for i in n:
		var v: int = clampi(int(roundf(float(d.decode_s16(i * 2)) * gain)), -32768, 32767)
		d.encode_s16(i * 2, v)
	var hasil := AudioStreamWAV.new()
	hasil.format = AudioStreamWAV.FORMAT_16_BITS
	hasil.mix_rate = w.mix_rate
	hasil.stereo = w.stereo
	hasil.loop_mode = w.loop_mode
	hasil.loop_begin = w.loop_begin
	hasil.loop_end = w.loop_end
	hasil.data = d
	return hasil

# Muat fail audio sebagai aliran gelung berasingan (loop tanpa jeda).
func _muat_gelung_audio(fail: String) -> AudioStream:
	var laluan: String = "res://audio/" + fail
	if fail.to_lower().ends_with(".wav"):
		var w_asal: AudioStream = null
		if FileAccess.file_exists(laluan):
			w_asal = AudioStreamWAV.load_from_file(laluan)
		if w_asal == null and ResourceLoader.exists(laluan):
			w_asal = load(laluan) as AudioStream
		if w_asal == null:
			push_warning("Sfx: fail bunyi gelung WAV tiada - " + laluan)
			return null
		var w := w_asal as AudioStreamWAV
		if w == null:
			return w_asal
		if w.resource_path == "":
			w.take_over_path(laluan)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		var saluran: int = 2 if w.stereo else 1
		var bait_sampel: int = 2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1
		if w.format == AudioStreamWAV.FORMAT_8_BITS:
			bait_sampel = 1
		w.loop_end = w.data.size() / (bait_sampel * saluran)
		return w
	if not ResourceLoader.exists(laluan):
		push_warning("Sfx: fail bunyi gelung tiada - " + laluan)
		return null
	var asal := load(laluan) as AudioStream
	if asal == null:
		return null
	var stream := asal.duplicate() as AudioStream
	if stream is AudioStreamMP3:
		var m := stream as AudioStreamMP3
		m.loop = true
		m.loop_offset = 0.0
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(roundf(w.get_length() * float(w.mix_rate)))
	return stream

# Daftar aliran gelung berasingan supaya bunyi satu tembakan tidak berulang.
func _sedia_gelung_stream(nama: String, fail: String) -> void:
	var stream := _muat_gelung_audio(fail)
	if stream == null:
		return
	_aliran_gelung[nama] = stream

# Daftar bunyi daripada fail WAV projek (aset biome).
func _sedia_fail(nama: String) -> void:
	var laluan: String = "res://assets/koloni_ant/bunyi/" + nama + ".wav"
	if not ResourceLoader.exists(laluan):
		push_warning("Sfx: fail bunyi tiada - " + laluan)
		return
	# Utamakan sumber WAV PCM di cakera supaya gain boleh diturunkan terus pada
	# sampel semasa pendaftaran. Fallback: aliran import (jika sumber tiada).
	var stream: AudioStream = null
	if FileAccess.file_exists(laluan):
		stream = AudioStreamWAV.load_from_file(laluan)
	if stream == null:
		stream = load(laluan) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		if w.format == AudioStreamWAV.FORMAT_16_BITS:
			w = _skala_gain_wav(w, GAIN_WAV_SEMUT)
			stream = w
		elif RMS_SEMUT_ASAL.has(nama):
			push_warning("Sfx: WAV semut bukan PCM 16-bit, gain pendaftaran dilangkau - " + nama)
	_rekod_rms(nama, stream)
	var senarai: Array = []
	for i in BILANGAN_PEMAIN:
		var pemain := AudioStreamPlayer.new()
		pemain.stream = stream
		pemain.process_mode = Node.PROCESS_MODE_ALWAYS
		pemain.bus = BUS_SFX
		add_child(pemain)
		senarai.append(pemain)
	_pemain[nama] = senarai
	_aliran[nama] = stream
	_giliran[nama] = 0

# Penapis satu kutub ringkas (low-pass).
func _lulus_rendah(s: PackedFloat32Array, kekerapan: float) -> void:
	var a: float = clampf(TAU * kekerapan / float(KADAR), 0.0, 1.0)
	var y: float = 0.0
	for i in s.size():
		y += a * (s[i] - y)
		s[i] = y

# Gema ringkas supaya bunyi terasa seperti dalam ruang besar.
func _gema(s: PackedFloat32Array, lengah: float, kekuatan: float) -> void:
	var d: int = int(lengah * KADAR)
	if d <= 0 or d >= s.size():
		return
	for i in range(d, s.size()):
		s[i] += s[i - d] * kekuatan

func _normal(s: PackedFloat32Array, sasaran: float) -> void:
	var puncak: float = 0.0
	for i in s.size():
		var v: float = absf(s[i])
		if v > puncak:
			puncak = v
	if puncak < 0.0001:
		return
	var g: float = sasaran / puncak
	for i in s.size():
		s[i] *= g

func _ke_stream(s: PackedFloat32Array, gelung: bool, kadar: int = KADAR) -> AudioStreamWAV:
	var bait := PackedByteArray()
	bait.resize(s.size() * 2)
	for i in s.size():
		var nilai: float = clampf(s[i], -1.0, 1.0)
		var v: int = clampi(int(roundf(nilai * PUNCAK)), -32768, 32767)
		var u: int = v
		if u < 0:
			u += 65536
		bait[i * 2] = u & 0xFF
		bait[i * 2 + 1] = (u >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = kadar
	stream.stereo = false
	stream.data = bait
	if gelung:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = s.size()
	return stream

# ---- Bunyi tembakan: laser berlapis + gema ruang ----------------------

func _jana(nama: String) -> AudioStreamWAV:
	if nama == "tembakan":
		return _jana_tembakan()
	if nama == "lombong":
		return _jana_lombong()
	if nama == "lendir":
		return _jana_lendir()
	if nama == "letupan":
		return _jana_letupan()
	if nama == "lendir_boss":
		return _jana_lendir_boss()
	if nama == "pecah":
		return _jana_pecah()
	if nama == "bina":
		return _jana_bina()
	if nama == "baiki":
		return _jana_baiki()
	if nama == "roboh":
		return _jana_roboh()
	if nama == "bina_siap":
		return _jana_siap(523.25, 783.99, 0.26)
	if nama == "baiki_siap":
		return _jana_siap(659.25, 987.77, 0.12)
	if nama == "roboh_siap":
		return _jana_roboh_siap()
	if nama == "rancang_ok":
		return _jana_rancang_ok()
	if nama == "rancang_gagal":
		return _jana_rancang_gagal()
	if nama == "retak":
		return _jana_retak()
	# Bunyi UI menu (klik, buka, tutup) guna bunyi yang sama seperti membuka
	# menu meja dapur, supaya semua menu berbunyi seragam.
	# Bunyi biome lebah.
	if nama == "lebah":
		return _jana_lebah()
	if nama == "lebah_amaran":
		return _jana_lebah_amaran()
	if nama == "lebah_sengat":
		return _jana_lebah_sengat()
	if nama == "madu":
		return _jana_madu()
	if nama == "ratu":
		return _jana_ratu()
	# Varian koloni: frekuensi berbeza supaya setiap sarang ada suara sendiri.
	if nama == "lebah_nila":
		return _jana_lebah(258.0, 34.0, 0.32)
	if nama == "lebah_amaran_nila":
		return _jana_lebah_amaran(310.0, 640.0)
	if nama == "sengat_nila":
		return _jana_lebah_sengat(2100.0, 420.0)
	if nama == "ratu_nila":
		return _jana_ratu(86.0, 129.0, 268.0)
	if nama == "lebah_magma":
		return _jana_lebah(102.0, 14.0, 0.52)
	if nama == "lebah_amaran_magma":
		return _jana_lebah_amaran(108.0, 205.0)
	if nama == "sengat_magma":
		return _jana_lebah_sengat(980.0, 120.0)
	if nama == "ratu_magma":
		return _jana_ratu(44.0, 66.0, 132.0)
	if nama == "kumbang":
		return _jana_kumbang()
	if nama == "capung":
		return _jana_capung()
	if nama == "ngengat":
		return _jana_ngengat()
	if nama == "kutip":
		return _jana_kutip()
	if nama == "kapal_enjin":
		return _jana_kapal_enjin()
	if nama == "kapal_tembak":
		return _jana_kapal_tembak()
	if nama == "kapal_board":
		return _jana_kapal_board()
	if nama == "kapal_unboard":
		return _jana_kapal_unboard()
	if nama == "railgun_on":
		return _jana_railgun_on()
	if nama == "railgun_off":
		return _jana_railgun_off()
	if nama == "respawn":
		return _jana_respawn()
	if nama == "klik" or nama == "menu_buka" or nama == "menu_tutup":
		return _jana_menu("menu_dapur")
	if nama.begins_with("masuk_"):
		return _jana_masuk(nama)
	# Menu perabot: satu bunyi per jenis (lihat _jana_menu).
	if nama.begins_with("menu_"):
		return _jana_menu(nama)
	push_warning("Sfx: bunyi tidak dikenali - " + nama)
	return null

func _jana_tembakan() -> AudioStreamWAV:
	var tempoh: float = 0.26
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var fasa_sub: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		# "Pew": frekuensi jatuh laju pada awal, perlahan kemudian.
		var f: float = lerpf(2100.0, 320.0, pow(maju, 0.55))
		fasa += TAU * f / float(KADAR)
		fasa_sub += TAU * (f * 0.5) / float(KADAR)
		# Sedikit vibrato + saturasi untuk badan bunyi yang padat.
		var vibrato: float = 0.06 * sin(TAU * 38.0 * t)
		var badan: float = sin(fasa + vibrato) + 0.4 * sin(fasa_sub)
		badan = clampf(badan * 1.5, -1.0, 1.0) * exp(-t * 15.0)
		# Desiran tekan udara pada saat peluru keluar.
		var desir: float = randf_range(-1.0, 1.0) * exp(-t * 110.0) * 0.55
		# "Thump" rendah untuk rasa berat.
		var dentum: float = sin(TAU * 95.0 * t) * exp(-t * 34.0) * 0.45
		s[i] = badan * 0.55 + desir + dentum
	_lulus_rendah(s, 5200.0)
	_gema(s, 0.045, 0.28)
	_gema(s, 0.095, 0.16)
	_normal(s, 0.9)
	return _ke_stream(s, false)

# ---- Bunyi melombong: ketukan batu + serpihan pecah -------------------

func _jana_lombong() -> AudioStreamWAV:
	# Bunyi batu hancur sepenuhnya berasaskan noise: tiada nada tetap,
	# jadi tiada langsung bunyi "dong".
	var tempoh: float = 0.30
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var a_tengah: float = clampf(TAU * 1800.0 / float(KADAR), 0.0, 1.0)
	var a_rendah: float = clampf(TAU * 200.0 / float(KADAR), 0.0, 1.0)
	var y_tengah: float = 0.0
	var y_rendah: float = 0.0
	var butir: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var putih: float = randf_range(-1.0, 1.0)
		y_tengah += a_tengah * (putih - y_tengah)
		y_rendah += a_rendah * (putih - y_rendah)
		# Impak: noise penuh yang reput dalam beberapa milisaat.
		var impak: float = putih * exp(-t * 230.0) * 0.85
		# Hancur: julat pertengahan (band-pass kasar), lembap dan berat.
		var hancur: float = (y_tengah - y_rendah) * exp(-t * 24.0) * 1.7
		# Kerikil: butir rawak yang makin jarang (tekstur retak).
		if randf() < 0.22 * exp(-t * 10.0):
			butir = randf_range(-1.0, 1.0) * randf_range(0.3, 0.7)
		butir *= 0.86
		s[i] = impak + hancur + butir
	_lulus_rendah(s, 6000.0)
	_normal(s, 0.9)
	return _ke_stream(s, false)

# ---- Ambient: satu fail MP3 gelung tetap (4 minit) ---------------------

# ---- Bunyi teleport: whoosh tenaga + nada sci-fi ---------------------

func _jana_teleport() -> AudioStreamWAV:
	var tempoh: float = 0.48
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var fasa_lapis: float = 0.0
	var noise_lulus: float = 0.0
	var a_noise: float = clampf(TAU * 1500.0 / float(KADAR), 0.0, 1.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		var f: float = lerpf(180.0, 1450.0, maju) if maju < 0.55 else lerpf(
			1450.0, 300.0, (maju - 0.55) / 0.45
		)
		fasa += TAU * f / float(KADAR)
		fasa_lapis += TAU * f * 1.51 / float(KADAR)
		var sampul: float = sin(PI * maju)
		var putih: float = randf_range(-1.0, 1.0)
		noise_lulus += a_noise * (putih - noise_lulus)
		var whoosh: float = (putih - noise_lulus) * sampul * 0.75
		var nada: float = (sin(fasa) + 0.35 * sin(fasa_lapis)) * sampul
		s[i] = whoosh + nada * 0.55
	_lulus_rendah(s, 5200.0)
	_gema(s, 0.075, 0.22)
	_normal(s, 0.88)
	return _ke_stream(s, false)

# ---- Bunyi lendir: "blup" basah + percikan ----------------------------

func _jana_lendir() -> AudioStreamWAV:
	var tempoh: float = 0.30
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var lembap: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		# Blup basah: frekuensi jatuh 560 -> 150 Hz dengan getaran kecil.
		var f: float = lerpf(560.0, 150.0, pow(maju, 0.8))
		fasa += TAU * f / float(KADAR)
		var badan: float = sin(fasa + 0.25 * sin(TAU * 26.0 * t))
		badan = clampf(badan * 1.6, -1.0, 1.0) * exp(-t * 9.0)
		# Percikan lendir melekit.
		lembap = lembap * 0.6 + randf_range(-1.0, 1.0) * 0.4
		var percik: float = lembap * exp(-t * 20.0) * 0.5
		s[i] = badan * 0.75 + percik
	_lulus_rendah(s, 2600.0)
	_normal(s, 0.85)
	return _ke_stream(s, false)

# ---- Bunyi letupan musuh: debum rendah + serpihan --------------------

func _jana_letupan() -> AudioStreamWAV:
	var tempoh: float = 0.75
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var gemuruh: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var f: float = lerpf(115.0, 34.0, t / tempoh)
		fasa += TAU * f / float(KADAR)
		var debum: float = sin(fasa) * exp(-t * 6.5) * 0.9
		# Riuh rendah yang pecah (noise ditapis).
		gemuruh = gemuruh * 0.85 + randf_range(-1.0, 1.0) * 0.15
		var hancur: float = gemuruh * exp(-t * 13.0) * 1.6
		# Serpihan kecil bertaburan.
		var retak: float = 0.0
		if randf() < 0.12 * exp(-t * 5.0):
			retak = randf_range(-1.0, 1.0) * 0.6
		s[i] = debum + hancur + retak
	_lulus_rendah(s, 1900.0)
	_gema(s, 0.09, 0.22)
	_normal(s, 0.95)
	return _ke_stream(s, false)

# ---- Bunyi lendir boss: semburan api ---------------------------------

func _jana_lendir_boss() -> AudioStreamWAV:
	var tempoh: float = 0.55
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var a_badan: float = clampf(TAU * 1200.0 / float(KADAR), 0.0, 1.0)
	var a_udara: float = clampf(TAU * 5200.0 / float(KADAR), 0.0, 1.0)
	var y_badan: float = 0.0
	var y_udara: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var putih: float = randf_range(-1.0, 1.0)
		y_badan += a_badan * (putih - y_badan)
		y_udara += a_udara * (putih - y_udara)
		var mula: float = 1.0 - exp(-t * 60.0)   # sembur keluar pantas
		var habis: float = exp(-t * 4.2)
		# Bergetar seperti api yang bergelogok.
		var layap: float = 0.8 + 0.2 * sin(TAU * 33.0 * t + 3.0 * sin(TAU * 7.0 * t))
		var sembur: float = (y_badan * 0.9 + (y_udara - y_badan) * 0.6) * mula * habis * layap
		var retak: float = 0.0
		if randf() < 0.04 * exp(-t * 3.0):
			retak = randf_range(-1.0, 1.0) * 0.35
		s[i] = sembur * 1.2 + retak
	_normal(s, 0.9)
	return _ke_stream(s, false)

# ---- Muzik rancak boss: gelung 8 ketukan -----------------------------

func _tambah_dentum(s: PackedFloat32Array, kadar: int, mula: float, f0: float, f1: float,
		panjang: float, amp: float, redam: float) -> void:
	var i0: int = int(mula * kadar)
	var jumlah: int = int(panjang * kadar)
	var fasa: float = 0.0
	for i in jumlah:
		var idx: int = (i0 + i) % s.size()  # bungkus supaya gelung licin
		var t: float = float(i) / float(kadar)
		fasa += TAU * lerpf(f0, f1, t / panjang) / float(kadar)
		s[idx] += sin(fasa) * exp(-t * redam) * amp

func _tambah_hitam(s: PackedFloat32Array, kadar: int, mula: float, panjang: float, amp: float) -> void:
	var i0: int = int(mula * kadar)
	var jumlah: int = int(panjang * kadar)
	var a: float = clampf(TAU * 1500.0 / float(kadar), 0.0, 1.0)
	var y: float = 0.0
	for i in jumlah:
		var idx: int = (i0 + i) % s.size()
		var t: float = float(i) / float(kadar)
		var putih: float = randf_range(-1.0, 1.0)
		y += a * (putih - y)
		s[idx] += (putih - y) * exp(-t * 75.0) * amp

func _tambah_nada(s: PackedFloat32Array, kadar: int, mula: float, f: float,
		panjang: float, amp: float, redam: float) -> void:
	var i0: int = int(mula * kadar)
	var jumlah: int = int(panjang * kadar)
	var fasa: float = 0.0
	for i in jumlah:
		var idx: int = (i0 + i) % s.size()
		var t: float = float(i) / float(kadar)
		fasa += TAU * f / float(kadar)
		var v: float = sin(fasa) + 0.5 * sin(fasa * 2.0) + 0.25 * sin(fasa * 3.0)
		var sampul: float = (1.0 - exp(-t * 90.0)) * exp(-t * redam)
		s[idx] += v * sampul * amp

func _tambah_kluster(s: PackedFloat32Array, kadar: int, mula: float, frekuensi: Array,
		panjang: float, amp: float, redam: float) -> void:
	var i0: int = int(mula * kadar)
	var jumlah: int = int(panjang * kadar)
	for i in jumlah:
		var idx: int = (i0 + i) % s.size()
		var t: float = float(i) / float(kadar)
		var v: float = 0.0
		for f in frekuensi:
			var fasa: float = TAU * float(f) * t
			v += sin(fasa) + 0.3 * sin(fasa * 3.0)
		v /= float(frekuensi.size())
		s[idx] += v * (1.0 - exp(-t * 120.0)) * exp(-t * redam) * amp

func _tambah_riser(s: PackedFloat32Array, kadar: int, mula: float, panjang: float, amp: float) -> void:
	var i0: int = int(mula * kadar)
	var jumlah: int = int(panjang * kadar)
	var a: float = clampf(TAU * 2000.0 / float(kadar), 0.0, 1.0)
	var y: float = 0.0
	var fasa: float = 0.0
	for i in jumlah:
		var idx: int = (i0 + i) % s.size()
		var t: float = float(i) / float(kadar)
		var maju: float = t / panjang
		var putih: float = randf_range(-1.0, 1.0)
		y += a * (putih - y)
		var tinggi: float = putih - y
		fasa += TAU * lerpf(120.0, 900.0, maju * maju) / float(kadar)
		s[idx] += (tinggi * 0.6 + sin(fasa) * 0.5) * pow(maju, 2.0) * amp

func _jana_rancak(bpm: float = 172.0, drive: float = 6.0, sasaran: float = 0.50) -> AudioStreamWAV:
	var kadar: int = KADAR_AMBIEN
	var ketuk: float = 60.0 / bpm
	var bil_ketuk: int = 8
	var tempoh: float = ketuk * bil_ketuk
	var n: int = int(kadar * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var langkah: float = ketuk * 0.25  # not keenam belas

	# Bass 16-hantaran dengan lompat oktaf: rasa kelam kabut dan gelisah.
	var bass := [55.0, 55.0, 110.0, 55.0, 77.78, 55.0, 73.42, 103.83]
	for i in 32:
		var mula: float = float(i) * langkah
		_tambah_nada(s, kadar, mula, bass[i % 8], langkah * 0.9, 0.30, 26.0)
		# Hi-hat setiap 16-hantaran, aksen pada ketuk.
		var aksen: float = 0.16 if i % 4 == 0 else 0.09
		_tambah_hitam(s, kadar, mula, 0.05, aksen)

	# Tendangan setiap ketuk + tendangan hantu antara ketuk.
	for b in bil_ketuk:
		var mula: float = float(b) * ketuk
		_tambah_dentum(s, kadar, mula, 160.0, 48.0, 0.22, 0.85, 18.0)
		_tambah_dentum(s, kadar, mula + ketuk * 0.35, 130.0, 45.0, 0.18, 0.58, 22.0)
		if b == 3 or b == 7:
			_tambah_dentum(s, kadar, mula + ketuk * 0.62, 150.0, 52.0, 0.10, 0.34, 34.0)

	# Snare utama + snare hantu supaya rentak terasa sesak.
	for b in [2, 6]:
		var mula: float = float(b) * ketuk
		_tambah_hitam(s, kadar, mula, 0.16, 0.40)
		_tambah_nada(s, kadar, mula, 190.0, 0.12, 0.28, 30.0)
	for b in [1, 5]:
		_tambah_hitam(s, kadar, float(b) * ketuk + ketuk * 0.5, 0.06, 0.14)

	# Kluster sumbang (A minor + tritone): biola histeria, dua ketuk sekali.
	var kluster_a := [220.0, 261.63, 311.13]
	var kluster_b := [233.08, 293.66, 349.23]
	for b in bil_ketuk:
		if b % 2 == 1:
			continue
		var mula: float = float(b) * ketuk
		var notas: Array = kluster_a if b % 4 == 0 else kluster_b
		_tambah_kluster(s, kadar, mula, notas, 0.18, 0.62, 16.0)
		if b == 2 or b == 6:
			_tambah_kluster(s, kadar, mula + ketuk * 0.5, notas, 0.12, 0.40, 22.0)

	# Melodi arpeggio tinggi: inilah yang paling jelas pada speaker kecil iPhone.
	var melodi := [587.33, 698.46, 880.0, 783.99, 659.25, 880.0, 1046.5, 880.0,
		587.33, 698.46, 880.0, 1174.66, 1046.5, 880.0, 783.99, 659.25]
	for i in bil_ketuk:
		_tambah_nada(s, kadar, float(i) * ketuk, melodi[i * 2], ketuk * 0.8, 0.26, 12.0)

	# Riser menegangkan setiap 4 ketuk.
	_tambah_riser(s, kadar, 0.0, ketuk * 4.0, 0.30)
	_tambah_riser(s, kadar, ketuk * 4.0, ketuk * 4.0, 0.42)

	# Dron rendah D1 yang bergetar perlahan (ancaman di belakang).
	for i in n:
		var t: float = float(i) / float(kadar)
		var getar: float = 0.6 + 0.4 * sin(TAU * 3.0 * t / tempoh)
		s[i] += sin(TAU * 36.71 * t) * 0.26 * getar

	_normal(s, 0.97)
	# Mampatan tanh kuat: RMS naik tinggi, jadi muzik terasa paling kuat
	# walaupun puncak kekal dalam had (tiada clipping).
	for i in n:
		s[i] = tanh(s[i] * drive)
	# 0.50 + ISIPADU_BOS 6.0 dB (~2x) = puncak ~1.0: sekuat mungkin tanpa clipping.
	_normal(s, sasaran)
	return _ke_stream(s, true, kadar)

# Versi perlahan muzik kawasan AquaHusk: kini muzik lawan (muzik_lawan).
func _jana_kawasan_bos() -> AudioStreamWAV:
	return _jana_rancak(124.0, 3.0, 0.55)

# ---- Bunyi meteorit pecah sepenuhnya: hancur besar -------------------

func _jana_pecah() -> AudioStreamWAV:
	var tempoh: float = 0.95
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var a_tengah: float = clampf(TAU * 2200.0 / float(KADAR), 0.0, 1.0)
	var a_rendah: float = clampf(TAU * 180.0 / float(KADAR), 0.0, 1.0)
	var y_tengah: float = 0.0
	var y_rendah: float = 0.0
	var fasa_gemuruh: float = 0.0
	var butir: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var putih: float = randf_range(-1.0, 1.0)
		y_tengah += a_tengah * (putih - y_tengah)
		y_rendah += a_rendah * (putih - y_rendah)
		# Letusan besar: noise penuh.
		var letus: float = putih * exp(-t * 55.0) * 0.9
		# Hancuran batu yang berterusan.
		var hancur: float = (y_tengah - y_rendah) * exp(-t * 7.0) * 1.5
		# Gemuruh rendah perlahan (rasa berat).
		fasa_gemuruh += TAU * lerpf(72.0, 34.0, t / tempoh) / float(KADAR)
		var gemuruh: float = sin(fasa_gemuruh) * exp(-t * 3.2) * 0.45
		# Serpihan bertaburan sepanjang letupan.
		if randf() < 0.30 * exp(-t * 3.5):
			butir = randf_range(-1.0, 1.0) * randf_range(0.25, 0.7)
		butir *= 0.9
		s[i] = letus + hancur + gemuruh + butir
	_lulus_rendah(s, 5200.0)
	_gema(s, 0.12, 0.25)
	_gema(s, 0.26, 0.14)
	_normal(s, 0.95)
	return _ke_stream(s, false)

# ---- Bunyi kerja bina: ketukan tukul pada struktur -------------------

func _jana_bina() -> AudioStreamWAV:
	var tempoh: float = 0.20
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var a_tengah: float = clampf(TAU * 2600.0 / float(KADAR), 0.0, 1.0)
	var a_rendah: float = clampf(TAU * 300.0 / float(KADAR), 0.0, 1.0)
	var y_tengah: float = 0.0
	var y_rendah: float = 0.0
	var fasa_dentum: float = 0.0
	var fasa_logam: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var putih: float = randf_range(-1.0, 1.0)
		y_tengah += a_tengah * (putih - y_tengah)
		y_rendah += a_rendah * (putih - y_rendah)
		fasa_dentum += TAU * lerpf(150.0, 62.0, clampf(t / 0.12, 0.0, 1.0)) / float(KADAR)
		fasa_logam += TAU * 1180.0 / float(KADAR)
		# Ketukan tukul: noise tajam + dentum rendah + dering logam.
		var ketuk: float = putih * exp(-t * 260.0) * 0.8
		var dentum: float = sin(fasa_dentum) * exp(-t * 26.0) * 0.7
		var dering: float = sin(fasa_logam) * exp(-t * 60.0) * 0.32
		var logam: float = (y_tengah - y_rendah) * exp(-t * 90.0) * 0.45
		s[i] = ketuk + dentum + dering + logam
	_lulus_rendah(s, 6500.0)
	_normal(s, 0.9)
	return _ke_stream(s, false)

# ---- Bunyi kerja baiki: tiga klik sepana ----------------------------

func _jana_baiki() -> AudioStreamWAV:
	var tempoh: float = 0.26
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	# Tiga klik sepana: bunyi baiki lebih "rapi" daripada ketukan tukul.
	var masa_klik := [0.0, 0.075, 0.15]
	for mula in masa_klik:
		var i0: int = int(float(mula) * KADAR)
		var panjang: int = int(0.06 * KADAR)
		var fasa: float = 0.0
		var y: float = 0.0
		var a: float = clampf(TAU * 3000.0 / float(KADAR), 0.0, 1.0)
		for i in panjang:
			var idx: int = i0 + i
			if idx >= n:
				break
			var t: float = float(i) / float(KADAR)
			var putih: float = randf_range(-1.0, 1.0)
			y += a * (putih - y)
			fasa += TAU * lerpf(900.0, 520.0, clampf(t / 0.06, 0.0, 1.0)) / float(KADAR)
			var klik: float = (putih - y) * exp(-t * 420.0) * 0.9
			var dering: float = sin(fasa) * exp(-t * 90.0) * 0.4
			s[idx] += klik + dering
	# Desiran alat ringan di latar supaya kedengaran seperti kerja berjalan.
	for i in n:
		var t: float = float(i) / float(KADAR)
		s[i] += randf_range(-1.0, 1.0) * 0.05 * exp(-t * 9.0)
	_lulus_rendah(s, 7000.0)
	_normal(s, 0.85)
	return _ke_stream(s, false)

# ---- Bunyi roboh: runtuhan kayu (siap) + kerja mencungkil -------------

# Penapis band-pass ringkas (state variable) untuk badan kayu.
func _lulus_jalur(s: PackedFloat32Array, kekerapan: float, q: float) -> void:
	var f: float = 2.0 * sin(PI * kekerapan / float(KADAR))
	var redam: float = 1.0 / maxf(q, 0.5)
	var rendah: float = 0.0
	var jalur: float = 0.0
	for i in s.size():
		var x: float = s[i]
		rendah += f * jalur
		var tinggi: float = x - rendah - redam * jalur
		jalur += f * tinggi
		s[i] = jalur

# Satu serpihan kayu jatuh: ketukan desir pendek yang ditapis (bukan nada).
func _serpihan_kayu(s: PackedFloat32Array, mula: float, kuat: float) -> void:
	var n: int = s.size()
	var i0: int = int(mula * float(KADAR))
	if i0 >= n or kuat <= 0.0:
		return
	var panjang: int = int(0.035 * float(KADAR))
	var f: float = 2.0 * sin(PI * randf_range(700.0, 1900.0) / float(KADAR))
	var redam: float = 1.0 / 2.5
	var rendah: float = 0.0
	var jalur: float = 0.0
	for i in panjang:
		var idx: int = i0 + i
		if idx >= n:
			break
		var t: float = float(i) / float(KADAR)
		var x: float = randf_range(-1.0, 1.0) * exp(-t * 140.0)
		rendah += f * jalur
		var tinggi: float = x - rendah - redam * jalur
		jalur += f * tinggi
		s[idx] += jalur * kuat * 1.4

# Roboh siap: papan patah, serpihan berderai dan gemuruh - semuanya berasaskan
# desir supaya kedengaran macam kayu pecah, bukan ketukan bernada.
func _jana_roboh_siap() -> AudioStreamWAV:
	var tempoh: float = 0.75
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)

	# 1) Retak besar: desir jalur lebar pendek, macam papan patah.
	var retak := PackedFloat32Array()
	retak.resize(n)
	for i in n:
		var t: float = float(i) / float(KADAR)
		retak[i] = randf_range(-1.0, 1.0) * exp(-t * 42.0)
	# Badan papan: retak ditapis pada dua frekuensi badan kayu.
	var badan: PackedFloat32Array = retak.duplicate()
	_lulus_jalur(badan, 620.0, 3.0)
	var badan2: PackedFloat32Array = retak.duplicate()
	_lulus_jalur(badan2, 1400.0, 2.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		s[i] += retak[i] * 0.6
		s[i] += badan[i] * 2.2 * exp(-t * 7.0)
		s[i] += badan2[i] * 1.6 * exp(-t * 11.0)

	# 2) Serpihan jatuh: ketukan desir pendek pada masa rawak.
	var masa: float = 0.015
	while masa < 0.55:
		_serpihan_kayu(s, masa, (1.0 - masa / 0.62) * randf_range(0.4, 0.9))
		masa += randf_range(0.012, 0.042)

	# 3) Gemuruh rendah + dentuman berat (struktur tumbang ke tanah).
	var gemuruh := PackedFloat32Array()
	gemuruh.resize(n)
	for i in n:
		gemuruh[i] = randf_range(-1.0, 1.0)
	_lulus_rendah(gemuruh, 240.0)
	var fasa_dentum: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		fasa_dentum += TAU * lerpf(110.0, 42.0, clampf(t / 0.25, 0.0, 1.0)) / float(KADAR)
		var dentum: float = sin(fasa_dentum) * exp(-t * 9.0) * 0.4
		s[i] += gemuruh[i] * 3.0 * exp(-t * 4.0) + dentum
	_lulus_rendah(s, 8500.0)
	_gema(s, 0.05, 0.18)
	_normal(s, 0.96)
	return _ke_stream(s, false)

# ---- Bunyi kerja roboh: retak dan hancur (kekal macam asal) ----------

func _jana_roboh() -> AudioStreamWAV:
	var tempoh: float = 0.30
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var a_tengah: float = clampf(TAU * 1400.0 / float(KADAR), 0.0, 1.0)
	var a_rendah: float = clampf(TAU * 220.0 / float(KADAR), 0.0, 1.0)
	var y_tengah: float = 0.0
	var y_rendah: float = 0.0
	var fasa_kerik: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var putih: float = randf_range(-1.0, 1.0)
		y_tengah += a_tengah * (putih - y_tengah)
		y_rendah += a_rendah * (putih - y_rendah)
		# Retak: noise pecah pendek.
		var retak: float = putih * exp(-t * 120.0) * 0.75
		# Hancur: jalur pertengahan yang reput perlahan.
		var hancur: float = (y_tengah - y_rendah) * exp(-t * 18.0) * 1.2
		# Struktur menegang (kayu/logam berderit).
		fasa_kerik += TAU * (240.0 + 120.0 * sin(TAU * 7.0 * t)) / float(KADAR)
		var kerik: float = sin(fasa_kerik) * exp(-t * 14.0) * 0.18
		s[i] = retak + hancur + kerik
	_lulus_rendah(s, 4800.0)
	_normal(s, 0.88)
	return _ke_stream(s, false)

# ---- Bunyi siap bina/baiki: dua nada + dentuman kecil -----------------
# Bina dan baiki kongsi bentuk yang sama; frekuensi berbeza memberi warna
# masing-masing (bina naik sederhana, baiki lebih cerah). Roboh ada bunyi
# runtuhan kayu sendiri di atas.

func _jana_siap(f1: float, f2: float, amp_dentum: float) -> AudioStreamWAV:
	var tempoh: float = 0.42
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var mula_nada2: float = 0.10
	var fasa1: float = 0.0
	var fasa2: float = 0.0
	var fasa_dentum: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		fasa1 += TAU * f1 / float(KADAR)
		fasa_dentum += TAU * lerpf(190.0, 70.0, clampf(t / 0.14, 0.0, 1.0)) / float(KADAR)
		var dentum: float = sin(fasa_dentum) * exp(-t * 30.0) * amp_dentum
		var naik1: float = 1.0 - exp(-t * 220.0)
		var v1: float = (sin(fasa1) + 0.35 * sin(fasa1 * 2.0)) * naik1 * exp(-t * 7.0) * 0.45
		var v2: float = 0.0
		if t >= mula_nada2:
			var t2: float = t - mula_nada2
			fasa2 += TAU * f2 / float(KADAR)
			var naik2: float = 1.0 - exp(-t2 * 220.0)
			v2 = (sin(fasa2) + 0.30 * sin(fasa2 * 2.0)) * naik2 * exp(-t2 * 6.0) * 0.42
		s[i] = v1 + v2 + dentum
	_lulus_rendah(s, 8000.0)
	_gema(s, 0.06, 0.18)
	_normal(s, 0.85)
	return _ke_stream(s, false)

# ---- Bunyi letak rancangan: berjaya / gagal -------------------------
# Wall, floor dan door kongsi bunyi yang sama supaya pemain kenal isyarat
# "rancangan diterima" dan "rancangan ditolak" tanpa perlu beza jenis.

# ---- Bunyi respawn: loceng lembut tiga nada naik ----------------------
func _jana_respawn() -> AudioStreamWAV:
	var tempoh: float = 0.52
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa1: float = 0.0
	var fasa2: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = clampf(t / tempoh, 0.0, 1.0)
		# Tiga nada lembut (C5, E5, G5) masuk bergilir, sampul lembut.
		var f1: float = 523.25 if maju < 0.34 else (659.25 if maju < 0.68 else 783.99)
		fasa1 += TAU * f1 / float(KADAR)
		fasa2 += TAU * f1 * 1.5 / float(KADAR)
		var sampul: float = sin(PI * maju)
		var naik: float = clampf(t / 0.04, 0.0, 1.0)
		var nada: float = (sin(fasa1) * 0.65 + sin(fasa2) * 0.20) * sampul * naik
		s[i] = nada * 0.55
	_lulus_rendah(s, 5200.0)
	_gema(s, 0.06, 0.18)
	_normal(s, 0.72)
	return _ke_stream(s, false)

# ---- Bunyi lembut animasi masuk objek (tiada fail media) ------------
func _jana_masuk(nama: String) -> AudioStreamWAV:
	var tempoh: float = 0.42
	if nama == "masuk_semut":
		tempoh = 0.26
	elif nama == "masuk_meteor":
		tempoh = 0.52
	elif nama == "masuk_hias":
		tempoh = 0.46
	elif nama == "masuk_tanah":
		tempoh = 0.38
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var desir := PackedFloat32Array()
	desir.resize(n)
	for i in n:
		desir[i] = randf_range(-1.0, 1.0)
	if nama == "masuk_hias":
		_tambah_nada(s, KADAR, 0.0, 784.0, 0.24, 0.32, 16.0)
		_tambah_nada(s, KADAR, 0.08, 1046.5, 0.28, 0.26, 14.0)
		_gema(s, 0.08, 0.2)
		_lulus_rendah(s, 5200.0)
	elif nama == "masuk_tuai":
		_tambah_nada(s, KADAR, 0.0, 392.0, 0.2, 0.38, 22.0)
		_tambah_nada(s, KADAR, 0.04, 587.33, 0.2, 0.22, 20.0)
		_lulus_rendah(s, 4600.0)
	elif nama == "masuk_meteor":
		var turun: PackedFloat32Array = desir.duplicate()
		_lulus_jalur(turun, 900.0, 1.6)
		for i in n:
			var t: float = float(i) / float(KADAR)
			var maju: float = clampf(t / tempoh, 0.0, 1.0)
			var sampul: float = sin(PI * clampf(maju / 0.75, 0.0, 1.0))
			s[i] += turun[i] * sampul * 1.6
		var dentum: PackedFloat32Array = desir.duplicate()
		_lulus_rendah(dentum, 170.0)
		var i0: int = int(tempoh * 0.62 * float(KADAR))
		for i in range(i0, n):
			var t2: float = float(i - i0) / float(KADAR)
			var sampul2: float = exp(-t2 * 26.0) * (1.0 - exp(-t2 * 180.0))
			s[i] += dentum[i] * sampul2 * 2.2
		_lulus_rendah(s, 4200.0)
	else:
		var rendah: PackedFloat32Array = desir.duplicate()
		var kf: float = 420.0
		if nama == "masuk_ikan":
			kf = 680.0
		elif nama == "masuk_terbang":
			kf = 1500.0
		elif nama == "masuk_semut":
			kf = 950.0
		_lulus_jalur(rendah, kf, 1.4)
		var f_dasar: float = 180.0
		if nama == "masuk_terbang":
			f_dasar = 260.0
		elif nama == "masuk_ikan":
			f_dasar = 320.0
		elif nama == "masuk_semut":
			f_dasar = 520.0
		for i in n:
			var t3: float = float(i) / float(KADAR)
			var maju3: float = clampf(t3 / tempoh, 0.0, 1.0)
			var sampul3: float = sin(PI * maju3)
			s[i] += rendah[i] * sampul3 * 0.8
			s[i] += sin(TAU * lerpf(f_dasar, f_dasar * 0.72, maju3) * t3) * exp(-t3 * 12.0) * 0.22
		_lulus_rendah(s, 4800.0)
	_normal(s, 0.62)
	return _ke_stream(s, false)

func _jana_rancang_ok() -> AudioStreamWAV:
	var tempoh: float = 0.16
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		# Nada naik pendek: bunyi "ting" tanda rancangan diterima.
		fasa += TAU * lerpf(680.0, 980.0, clampf(t / tempoh, 0.0, 1.0)) / float(KADAR)
		var naik: float = 1.0 - exp(-t * 300.0)
		var nada: float = (sin(fasa) + 0.28 * sin(fasa * 2.0)) * naik * exp(-t * 22.0)
		# Klik halus di awal supaya terasa seperti tanda diletak.
		var klik: float = randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.25
		s[i] = nada * 0.7 + klik
	_lulus_rendah(s, 7000.0)
	_normal(s, 0.85)
	return _ke_stream(s, false)

func _jana_rancang_gagal() -> AudioStreamWAV:
	var tempoh: float = 0.09
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		# "Tet" pendek: satu denyut yang terus putus, isyarat "tak boleh".
		fasa += TAU * 320.0 / float(KADAR)
		var naik: float = 1.0 - exp(-t * 900.0)
		var nada: float = (sin(fasa) + 0.30 * sin(fasa * 3.0)) * naik * exp(-t * 45.0)
		s[i] = nada * 0.6
	_lulus_rendah(s, 3200.0)
	_normal(s, 0.85)
	return _ke_stream(s, false)


# ---- Bunyi retak: struktur cedera tetapi belum pecah -----------------

func _jana_retak() -> AudioStreamWAV:
	var tempoh: float = 0.16
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	# Retak tajam: desir pendek yang ditapis pada dua badan kayu.
	var asas := PackedFloat32Array()
	asas.resize(n)
	for i in n:
		var t: float = float(i) / float(KADAR)
		asas[i] = randf_range(-1.0, 1.0) * exp(-t * 120.0)
	var b1: PackedFloat32Array = asas.duplicate()
	_lulus_jalur(b1, 900.0, 3.0)
	var b2: PackedFloat32Array = asas.duplicate()
	_lulus_jalur(b2, 1800.0, 2.0)
	var fasa: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		fasa += TAU * lerpf(180.0, 90.0, clampf(t / 0.1, 0.0, 1.0)) / float(KADAR)
		var dentum: float = sin(fasa) * exp(-t * 45.0) * 0.3
		s[i] = asas[i] * 0.7 + b1[i] * 1.8 + b2[i] * 1.1 + dentum
	_lulus_rendah(s, 9000.0)
	_normal(s, 0.9)
	return _ke_stream(s, false)


# ---- Bunyi menu perabot: satu tekstur per jenis -----------------------
# Pendek (~0.34s) supaya buka/tutup menu berulang kali tidak menggangu.

func _jana_menu(nama: String) -> AudioStreamWAV:
	var tempoh: float = 0.34
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	if nama == "menu_relau":
		# Relau: dentum logam berat + raungan api yang naik perlahan.
		_tambah_dentum(s, KADAR, 0.0, 150.0, 62.0, 0.30, 0.55, 14.0)
		var api := PackedFloat32Array()
		api.resize(n)
		for i in n:
			var ta: float = float(i) / float(KADAR)
			api[i] = randf_range(-1.0, 1.0) * (1.0 - exp(-ta * 26.0)) * exp(-ta * 7.0)
		_lulus_jalur(api, 650.0, 1.6)
		for i in n:
			s[i] += api[i] * 1.5
		_lulus_rendah(s, 3200.0)
	elif nama == "menu_fabrikasi":
		# Fabrikasi: klik geganti + motor servo yang menaik.
		_tambah_hitam(s, KADAR, 0.0, 0.05, 0.55)
		var fasa: float = 0.0
		for i in n:
			var tm: float = float(i) / float(KADAR)
			var maju: float = clampf(tm / 0.28, 0.0, 1.0)
			fasa += TAU * lerpf(170.0, 300.0, maju) / float(KADAR)
			var gigi: float = fposmod(fasa / TAU, 1.0) * 2.0 - 1.0
			s[i] += gigi * (1.0 - exp(-tm * 60.0)) * exp(-tm * 9.0) * 0.40
		_lulus_rendah(s, 5200.0)
	elif nama == "menu_dapur":
		# Dapur: dua denting seramik + ketukan kayu lembut.
		_tambah_dentum(s, KADAR, 0.0, 260.0, 155.0, 0.12, 0.40, 28.0)
		_tambah_nada(s, KADAR, 0.0, 1180.0, 0.30, 0.48, 15.0)
		_tambah_nada(s, KADAR, 0.035, 1760.0, 0.26, 0.30, 22.0)
		_lulus_rendah(s, 6800.0)
	elif nama == "menu_cas":
		# Stesen cas: dengung elektrik naik + percikan di hujung.
		var fasa_c: float = 0.0
		for i in n:
			var tc: float = float(i) / float(KADAR)
			var maju_c: float = clampf(tc / 0.26, 0.0, 1.0)
			fasa_c += TAU * lerpf(320.0, 520.0, maju_c) / float(KADAR)
			var getar: float = 0.55 + 0.45 * signf(sin(TAU * 46.0 * tc))
			s[i] += sin(fasa_c) * getar * (1.0 - exp(-tc * 70.0)) * exp(-tc * 8.0) * 0.45
		_tambah_hitam(s, KADAR, 0.16, 0.06, 0.35)
		_lulus_rendah(s, 5200.0)
	elif nama == "menu_solar":
		# Solar: kilau kaca tinggi + denyut lembut.
		var kaca := PackedFloat32Array()
		kaca.resize(n)
		for i in n:
			var tk: float = float(i) / float(KADAR)
			kaca[i] = randf_range(-1.0, 1.0) * (1.0 - exp(-tk * 80.0)) * exp(-tk * 11.0)
		_lulus_jalur(kaca, 4200.0, 3.0)
		for i in n:
			s[i] += kaca[i] * 1.7
		_tambah_nada(s, KADAR, 0.02, 1520.0, 0.30, 0.22, 12.0)
	elif nama == "menu_inverter":
		# Inverter: dengung kuasa rendah yang pudar + klik geganti.
		var fasa_i: float = 0.0
		for i in n:
			var ti: float = float(i) / float(KADAR)
			fasa_i += TAU * 98.0 / float(KADAR)
			var hum: float = sin(fasa_i) + 0.45 * sin(fasa_i * 2.0) + 0.22 * sin(fasa_i * 3.0)
			s[i] += hum * (1.0 - exp(-ti * 50.0)) * exp(-ti * 6.5) * 0.45
		_tambah_hitam(s, KADAR, 0.0, 0.04, 0.30)
		_lulus_rendah(s, 2000.0)
	elif nama == "menu_kajian":
		# Meja kajian: tiga bip digital menaik.
		_tambah_nada(s, KADAR, 0.0, 880.0, 0.10, 0.32, 26.0)
		_tambah_nada(s, KADAR, 0.06, 1180.0, 0.10, 0.30, 26.0)
		_tambah_nada(s, KADAR, 0.12, 1560.0, 0.16, 0.28, 20.0)
		_lulus_rendah(s, 7000.0)
	else:
		return null
	_normal(s, 0.85)
	return _ke_stream(s, false)


# ---- Bunyi lebah: dengung sayap --------------------------------------

func _jana_lebah(f_dasar: float = 168.0, getar_hz: float = 23.0,
		tempoh: float = 0.42) -> AudioStreamWAV:
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa1: float = 0.0
	var fasa2: float = 0.0
	var fasa3: float = 0.0
	var lulus: float = 0.0
	var a_putih: float = clampf(TAU * 1400.0 / float(KADAR), 0.0, 1.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		# Kepakan sayap berdenyut (dengung klasik lebah).
		var f: float = f_dasar + 16.0 * sin(TAU * 3.2 * t)
		fasa1 += TAU * f / float(KADAR)
		fasa2 += TAU * (f * 1.5) / float(KADAR)
		fasa3 += TAU * (f * 0.5) / float(KADAR)
		var putih: float = randf_range(-1.0, 1.0)
		lulus += a_putih * (putih - lulus)
		var dengung: float = sin(fasa1) * 0.62 + sin(fasa2) * 0.2 + sin(fasa3) * 0.3
		var getar: float = 0.55 + 0.45 * sin(TAU * getar_hz * t)
		var sampul: float = sin(PI * clampf(maju, 0.0, 1.0))
		s[i] = (dengung * getar + lulus * 0.22) * sampul
	_lulus_rendah(s, 2800.0)
	_normal(s, 0.85)
	return _ke_stream(s, false)


# ---- Bunyi sengatan: zap tajam + klik ---------------------------------

# Dengung amaran: nada naik 190 -> 380 Hz sambil amplitud membesar.
# Bunyi ini yang beri pemain isyarat "sengatan datang" sebelum lantunan.
func _jana_lebah_amaran(f1: float = 190.0, f2: float = 380.0) -> AudioStreamWAV:
	var tempoh: float = 0.5
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa1: float = 0.0
	var fasa2: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		var f: float = lerpf(f1, f2, maju * maju)
		fasa1 += TAU * f / float(KADAR)
		fasa2 += TAU * (f * 1.5) / float(KADAR)
		var amp: float = 0.25 + 0.75 * maju
		var bunyi: float = sin(fasa1) * 0.55 + sin(fasa2) * 0.22
		# Sedikit gelombang persegi supaya terdengar "marah", bukan nada tulen.
		bunyi += signf(sin(fasa1)) * 0.1
		s[i] = bunyi * amp * 0.5
	_normal(s, 0.85)
	return _ke_stream(s, false)


func _jana_lebah_sengat(f_besar: float = 1500.0, f_kecil: float = 240.0) -> AudioStreamWAV:
	var tempoh: float = 0.20
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		var f: float = lerpf(f_besar, f_kecil, pow(maju, 0.55))
		fasa += TAU * f / float(KADAR)
		var badan: float = (sin(fasa) + 0.35 * sin(fasa * 2.03)) * exp(-t * 17.0)
		var klik: float = randf_range(-1.0, 1.0) * exp(-t * 160.0) * 0.55
		s[i] = badan * 0.75 + klik
	_lulus_rendah(s, 6200.0)
	_normal(s, 0.9)
	return _ke_stream(s, false)


# ---- Bunyi madu: blup manis + kilau -----------------------------------

func _jana_madu() -> AudioStreamWAV:
	var tempoh: float = 0.34
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var fasa_kilau: float = 0.0
	var lembap: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		var f: float = lerpf(520.0, 128.0, pow(maju, 0.7))
		fasa += TAU * f / float(KADAR)
		# Gelembung kecil di dalam bunyi blup.
		var gelembung: float = 0.18 * sin(TAU * 15.0 * t) * exp(-t * 5.0)
		var badan: float = (sin(fasa) + gelembung) * exp(-t * 8.0)
		lembap = lembap * 0.7 + randf_range(-1.0, 1.0) * 0.3
		fasa_kilau += TAU * 1760.0 / float(KADAR)
		var kilau: float = sin(fasa_kilau) * exp(-t * 26.0) * 0.2
		s[i] = badan * 0.8 + lembap * exp(-t * 16.0) * 0.25 + kilau
	_lulus_rendah(s, 4200.0)
	_normal(s, 0.85)
	return _ke_stream(s, false)


# ---- Bunyi ratu: hon rendah + gemersik sayap -------------------------

func _jana_ratu(f_rendah: float = 62.0, f_tengah: float = 93.0,
		f_tinggi: float = 196.0) -> AudioStreamWAV:
	var tempoh: float = 1.25
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa_rendah: float = 0.0
	var fasa_tengah: float = 0.0
	var fasa_tinggi: float = 0.0
	var lulus: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		var naik: float = 1.0 - exp(-t * 9.0)
		var turun: float = exp(-t * 3.0)
		fasa_rendah += TAU * (f_rendah + 3.0 * sin(TAU * 4.5 * t)) / float(KADAR)
		fasa_tengah += TAU * (f_tengah + 4.0 * sin(TAU * 5.5 * t)) / float(KADAR)
		fasa_tinggi += TAU * f_tinggi / float(KADAR)
		lulus += clampf(TAU * 900.0 / float(KADAR), 0.0, 1.0) * (randf_range(-1.0, 1.0) - lulus)
		var hon: float = sin(fasa_rendah) * 0.6 + sin(fasa_tengah) * 0.3 + sin(fasa_tinggi) * 0.16
		var sayap: float = lulus * 0.5 * (0.6 + 0.4 * sin(TAU * 19.0 * t))
		s[i] = (hon * naik * turun + sayap * naik * exp(-t * 2.0)) * sin(PI * clampf(maju, 0.0, 1.0))
	_lulus_rendah(s, 3000.0)
	_gema(s, 0.11, 0.24)
	_gema(s, 0.23, 0.14)
	_normal(s, 0.92)
	return _ke_stream(s, false)


# ---- Penghuni kecil biome: kumbang, capung, ngengat -------------------

# Kumbang: klik cengkerik pendek dan rendah.
func _jana_kumbang() -> AudioStreamWAV:
	var tempoh: float = 0.26
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var f: float = lerpf(540.0, 320.0, t / tempoh)
		fasa += TAU * f / float(KADAR)
		var klik: float = randf_range(-1.0, 1.0) * exp(-t * 220.0)
		var badan: float = sin(fasa) * exp(-t * 34.0) * 0.6
		s[i] = badan + klik * 0.35
	_lulus_rendah(s, 3200.0)
	_normal(s, 0.8)
	return _ke_stream(s, false)


# Capung: kepakan sayap laju dan nipis.
func _jana_capung() -> AudioStreamWAV:
	var tempoh: float = 0.34
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var lulus: float = 0.0
	var a: float = clampf(TAU * 2600.0 / float(KADAR), 0.0, 1.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		lulus += a * (randf_range(-1.0, 1.0) - lulus)
		var getar: float = 0.35 + 0.65 * absf(sin(TAU * 46.0 * t))
		var sampul: float = sin(PI * clampf(maju, 0.0, 1.0))
		s[i] = lulus * getar * sampul * 1.6
	_lulus_rendah(s, 5200.0)
	_normal(s, 0.55)
	return _ke_stream(s, false)


# Ngengat: desiran lembut dengan kilau tinggi.
func _jana_ngengat() -> AudioStreamWAV:
	var tempoh: float = 0.6
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var fasa_kilau: float = 0.0
	var lulus: float = 0.0
	var a: float = clampf(TAU * 900.0 / float(KADAR), 0.0, 1.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		fasa += TAU * 132.0 / float(KADAR)
		fasa_kilau += TAU * 1320.0 / float(KADAR)
		lulus += a * (randf_range(-1.0, 1.0) - lulus)
		var desir: float = lulus * 0.5 + sin(fasa) * 0.22
		var kilau: float = sin(fasa_kilau) * 0.1 * exp(-t * 3.0)
		s[i] = (desir + kilau) * sin(PI * clampf(maju, 0.0, 1.0))
	_lulus_rendah(s, 3600.0)
	_normal(s, 0.6)
	return _ke_stream(s, false)


# Enjin kapal kecil: raungan rendah yang naik dan hilang.
func _jana_kapal_enjin() -> AudioStreamWAV:
	var tempoh: float = 0.9
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var lulus: float = 0.0
	var a: float = clampf(TAU * 1400.0 / float(KADAR), 0.0, 1.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		var f: float = lerpf(88.0, 146.0, maju)
		fasa += TAU * f / float(KADAR)
		lulus += a * (randf_range(-1.0, 1.0) - lulus)
		var enjin: float = (sin(fasa) + 0.4 * sin(fasa * 2.0)) * 0.5 + lulus * 0.7
		s[i] = enjin * (1.0 - exp(-t * 7.0)) * exp(-t * 2.2) * sin(PI * clampf(maju, 0.0, 1.0))
	_lulus_rendah(s, 2600.0)
	_normal(s, 0.85)
	return _ke_stream(s, false)

# Meriam kapal kecil: dua denyut laser naik yang ringkas.
func _jana_kapal_tembak() -> AudioStreamWAV:
	var tempoh: float = 0.18
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var fasa_bawah: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = t / tempoh
		var f: float = lerpf(1800.0, 620.0, pow(maju, 0.4))
		fasa += TAU * f / float(KADAR)
		fasa_bawah += TAU * (f * 0.5) / float(KADAR)
		var laser: float = sin(fasa) + 0.35 * sin(fasa_bawah)
		var desir: float = randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.3
		s[i] = (laser * 0.7 + desir) * exp(-t * 16.0)
	_lulus_rendah(s, 4800.0)
	_gema(s, 0.05, 0.24)
	_normal(s, 0.85)
	return _ke_stream(s, false)


# Naik kapal: kunci palka logam ditutup, kemudian enjin dihidupkan.
func _jana_kapal_board() -> AudioStreamWAV:
	var tempoh: float = 0.55
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa_enjin: float = 0.0
	var lulus: float = 0.0
	var a: float = clampf(TAU * 900.0 / float(KADAR), 0.0, 1.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		# Kunci palka: dua ketukan logam pendek di awal.
		var ketuk_1: float = randf_range(-1.0, 1.0) * exp(-t * 95.0) * 0.75
		var ketuk_2: float = 0.0
		if t >= 0.11:
			var t2: float = t - 0.11
			ketuk_2 = randf_range(-1.0, 1.0) * exp(-t2 * 120.0) * 0.6
		# Enjin hidup: dengung naik dari 70 ke 150 Hz.
		var maju: float = clampf(t / 0.45, 0.0, 1.0)
		fasa_enjin += TAU * lerpf(70.0, 150.0, maju) / float(KADAR)
		lulus += a * (randf_range(-1.0, 1.0) - lulus)
		var nyala: float = (1.0 - exp(-t * 5.0)) * exp(-t * 3.0)
		var enjin: float = (sin(fasa_enjin) * 0.6 + lulus * 0.5) * nyala
		s[i] = ketuk_1 + ketuk_2 + enjin * 0.7
	_lulus_rendah(s, 3000.0)
	_normal(s, 0.86)
	return _ke_stream(s, false)


# Keluar kapal: palka terbuka (desis tekanan) dan enjin mati.
func _jana_kapal_unboard() -> AudioStreamWAV:
	var tempoh: float = 0.45
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var desis: float = 0.0
	var a_tinggi: float = clampf(TAU * 3600.0 / float(KADAR), 0.0, 1.0)
	for i in n:
		var t: float = float(i) / float(KADAR)
		# Desis udara keluar dari palka.
		desis += a_tinggi * (randf_range(-1.0, 1.0) - desis)
		var hembus: float = desis * (1.0 - exp(-t * 40.0)) * exp(-t * 9.0) * 1.4
		# Dengung enjin turun dan mati.
		var maju: float = clampf(t / 0.4, 0.0, 1.0)
		fasa += TAU * lerpf(150.0, 58.0, maju) / float(KADAR)
		var enjin: float = sin(fasa) * exp(-t * 6.0) * 0.35
		# Ketukan palka dibuka.
		var ketuk: float = randf_range(-1.0, 1.0) * exp(-t * 140.0) * 0.5
		s[i] = hembus + enjin + ketuk
	_lulus_rendah(s, 5200.0)
	_normal(s, 0.84)
	return _ke_stream(s, false)


# Rail gun dihidupkan: cas tenaga naik, tamat dengan "ting" terang.
func _jana_railgun_on() -> AudioStreamWAV:
	var tempoh: float = 0.42
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	var fasa_ting: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = clampf(t / 0.30, 0.0, 1.0)
		# Cas: frekuensi memanjat dari 220 ke 900 Hz.
		fasa += TAU * lerpf(220.0, 900.0, maju * maju) / float(KADAR)
		var cas: float = (sin(fasa) + 0.3 * sin(fasa * 2.0)) * (1.0 - exp(-t * 18.0)) * exp(-t * 7.0) * 0.5
		# Kilau siap: nada tinggi pada hujung cas.
		var ting: float = 0.0
		if t >= 0.26:
			var t2: float = t - 0.26
			fasa_ting += TAU * 1560.0 / float(KADAR)
			ting = sin(fasa_ting) * exp(-t2 * 22.0) * 0.42
		s[i] = cas + ting
	_lulus_rendah(s, 7500.0)
	_gema(s, 0.06, 0.2)
	_normal(s, 0.85)
	return _ke_stream(s, false)


# Rail gun dimatikan: tenaga turun dan mati, dengan klik geganti.
func _jana_railgun_off() -> AudioStreamWAV:
	var tempoh: float = 0.36
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	var fasa: float = 0.0
	for i in n:
		var t: float = float(i) / float(KADAR)
		var maju: float = clampf(t / 0.32, 0.0, 1.0)
		# Frekuensi jatuh 820 ke 120 Hz.
		fasa += TAU * lerpf(820.0, 120.0, pow(maju, 0.6)) / float(KADAR)
		var turun: float = (sin(fasa) + 0.25 * sin(fasa * 2.0)) * exp(-t * 8.0) * 0.55
		# Klik geganti di awal.
		var klik: float = randf_range(-1.0, 1.0) * exp(-t * 180.0) * 0.45
		s[i] = turun + klik
	_lulus_rendah(s, 4200.0)
	_normal(s, 0.8)
	return _ke_stream(s, false)

# Kutipan sumber: dua nada naik yang bersih.
func _jana_kutip() -> AudioStreamWAV:
	var tempoh: float = 0.3
	var n: int = int(KADAR * tempoh)
	var s := PackedFloat32Array()
	s.resize(n)
	_tambah_nada(s, KADAR, 0.0, 880.0, 0.16, 0.34, 22.0)
	_tambah_nada(s, KADAR, 0.09, 1320.0, 0.2, 0.3, 18.0)
	_gema(s, 0.1, 0.18)
	_lulus_rendah(s, 6000.0)
	_normal(s, 0.75)
	return _ke_stream(s, false)
