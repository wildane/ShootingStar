extends Node

## Ujian headless pembaikan bot:
## G1-G4: Bot dalam botbase (ada gate utama) mesti jalan ke gate (141,186) dan
## melintas ke angkasa; masuk semula melalui gate; gagal tidak dilapor selesai.
## A1-A3: Modul manual kekal; tiada auto pilih/tukar ke energi/pulih.
## H1: Hunger basi (StatusPemain 94) tidak dipilih semula.

const BOT_GATE_STORAGE := preload("res://bot/storage/BotGateStorage.gd")
const BOT_NAV_STORAGE := preload("res://bot/storage/BotNavStorage.gd")
const BOT_STORAGE := preload("res://bot/storage/BotStorage.gd")
const BOT_MAIN := preload("res://bot/bot_main.gd")

class FakeInput extends RefCounted:
	var bot = null
	func tekan_wasd(_k: Array) -> void:
		pass
	func lepas_semua_wasd() -> void:
		pass
	func klik_dunia(pos: Vector2) -> void:
		if bot != null:
			await bot.klik_gate(pos)

class FakeNav extends RefCounted:
	var bot = null
	var lawatan: Array = []
	func jalan_grid(sasaran: Vector2, _julat: float = 4.0, _maks: float = 20.0, _label: String = "", _berhenti_gate: bool = false) -> bool:
		lawatan.append(sasaran)
		if bot != null and bot._pemain != null:
			bot._pemain.global_position = sasaran
			bot.semak_gate_dalam_julat()
		return true
	func jalan_ke(sasaran: Vector2, _julat: float = 6.0, _maks: float = 8.0, _label: String = "") -> bool:
		return await jalan_grid(sasaran)

class FakeGate extends Node2D:
	var player_in_range := false
	var jumlah_digunakan := 0
	var boleh_dicapai := true

class FakeNavKawasan extends RefCounted:
	var asteroid_pusat := Vector2.ZERO
	var asteroid_jejari := 0.0
	var main_rect := Rect2()
	func dalam_asteroid_fizik(c: Vector2) -> bool:
		return asteroid_jejari > 0.0 and c.distance_to(asteroid_pusat) <= asteroid_jejari
	func dalam_base_fizikal(c: Vector2) -> bool:
		return main_rect.has_point(c)

class FakeNavStorageKongsi extends RefCounted:
	var lintas_panggilan := 0
	func ada_grid() -> bool:
		return true
	func cari_pintu(_sasaran: Vector2 = Vector2.INF, _ke_dalam: bool = true, _pilihan: Vector2 = Vector2.INF) -> Dictionary:
		return {"ok": true, "pusat": Vector2(141.0, 186.0), "dalam": Vector2(141.0, 208.0),
			"luar": Vector2(141.0, 130.0), "normal": Vector2.UP}
	func lintas_pintu(_sasaran: Vector2 = Vector2.INF, _ke_dalam: bool = true, _maks: float = 16.0, _pilihan: Vector2 = Vector2.INF) -> bool:
		lintas_panggilan += 1
		return false

class FakeBotGate extends RefCounted:
	func adalah_botbase() -> bool:
		return true
	func cari_gate() -> void:
		pass

class GateZonUji extends StaticBody2D:
	var player_in_range := false
	func _init() -> void:
		var area := Area2D.new()
		area.name = "Area2D"
		add_child(area)
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(80.0, 140.0)
		cs.shape = rs
		cs.position = Vector2(0.0, -20.0)
		area.add_child(cs)

class FakeGridKawasan extends Node:
	var pusat_ast := Vector2.ZERO
	var jejari_ast := 70.0
	func sel_untuk(p: Vector2) -> Vector2i:
		return Vector2i(int(floor(p.x / 16.0)), int(floor(p.y / 16.0)))
	func tengah_sel(sel: Vector2i) -> Vector2:
		return Vector2(float(sel.x) * 16.0 + 8.0, float(sel.y) * 16.0 + 8.0)
	func semak_sel(sel: Vector2i) -> Dictionary:
		var d: bool = tengah_sel(sel).distance_to(pusat_ast) <= jejari_ast
		return {"sebab": "" if d else "luar_asteroid", "dalam_asteroid": d,
			"ada_floor": d, "boleh_dilalui": true, "tersekat": false}
	func versi_dinamik() -> int:
		return 0
	func tersekat_titik(_p: Vector2) -> bool:
		return false
	func _dalam_asteroid(p: Vector2) -> bool:
		return p.distance_to(pusat_ast) <= jejari_ast

class BotUji extends Node:
	const JEJARI_LALUAN := 18.0
	var _pemain: Node2D = null
	var _gate: Node2D = null
	var _level: Node = null
	var _state := "base"
	var bot_gate = FakeBotGate.new()
	var bot_gate_storage = null
	var bot_storage = null
	var bot_nav_lombong = FakeNav.new()
	var bot_nav_storage = null
	var bot_input_lombong = FakeInput.new()
	var bot_input_storage = FakeInput.new()
	var bot_input_asteroid = FakeInput.new()
	var bot_pulih = null
	var klik_berkesan := true
	var log: Array = []

	func _di_base() -> bool:
		return _state == "base"

	func _nama_state() -> String:
		return "BaseState" if _state == "base" else "AngkasaState"

	func tenaga() -> float:
		return 100.0

	func _log(teks: String) -> void:
		log.append(teks)

	func _tunggu(saat: float) -> void:
		await get_tree().create_timer(saat).timeout

	func semak_gate_dalam_julat() -> void:
		if _pemain == null or _gate == null:
			return
		var gp: Vector2 = _gate.global_position
		var p: Vector2 = _pemain.global_position
		if absf(p.x - gp.x) <= 24.0 and p.y >= gp.y - 82.0 and p.y <= gp.y + 36.0:
			_gate.set("player_in_range", true)

	func klik_gate(pos: Vector2) -> void:
		if _gate == null or _pemain == null or not bool(_gate.get("player_in_range")):
			return
		if pos.distance_to(_gate.global_position + Vector2(0.0, -8.0)) > 20.0:
			return
		if not klik_berkesan:
			return
		_gate.set("jumlah_digunakan", int(_gate.get("jumlah_digunakan")) + 1)
		var gp: Vector2 = _gate.global_position
		if _pemain.global_position.y > gp.y:
			# Keluar base: teleport ke sisi angkasa (atas gate), state AngkasaState.
			_pemain.global_position = gp + Vector2(3.0, -58.0)
			_state = "angkasa"
		else:
			# Masuk base: teleport ke sisi dalam base (bawah gate), state BaseState.
			_pemain.global_position = gp + Vector2(3.0, 14.0)
			_state = "base"
		_gate.set("player_in_range", false)
		semak_gate_dalam_julat()

class FakeStatus extends Node:
	var hunger := 94.0
	var oxygen := 100.0

class FakeEnergy extends RefCounted:
	var nilai := 100.0
	func tenaga() -> float:
		return nilai

class FakePulih extends RefCounted:
	var perlu := false
	func perlu_pulih() -> bool:
		return perlu

class FakeModul extends RefCounted:
	var perlu := false
	func perlu_hunger() -> bool:
		return perlu
	func perlu_thirsty() -> bool:
		return false
	func perlu_overweight() -> bool:
		return false

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _bina_bot_gate() -> Dictionary:
	var bot = BotUji.new()
	bot.name = "BotUji"
	add_child(bot)
	var pemain := Node2D.new()
	pemain.name = "Pemain"
	bot.add_child(pemain)
	var gate := FakeGate.new()
	gate.name = "Doorway"
	bot.add_child(gate)
	gate.global_position = Vector2(141.0, 186.0)
	bot._pemain = pemain
	bot._gate = gate
	bot.bot_nav_lombong.bot = bot
	bot.bot_input_lombong.bot = bot
	bot.bot_input_storage.bot = bot
	bot.bot_gate_storage = BOT_GATE_STORAGE.new(bot)
	return {"bot": bot, "pemain": pemain, "gate": gate}

func _uji_gate() -> void:
	var f := _bina_bot_gate()
	var bot: BotUji = f["bot"]
	var pemain: Node2D = f["pemain"]
	var gate: FakeGate = f["gate"]
	# G1-G2: Bot jauh di (-248,312) BaseState mesti pergi ke gate dan keluar.
	pemain.global_position = Vector2(-248.0, 312.0)
	bot._state = "base"
	var ok: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(true)
	_semak(ok and bot._state == "angkasa" and pemain.global_position.y < gate.global_position.y,
		"G1: bot keluar gate utama dan state jadi angkasa (pos %.0f,%.0f state=%s)" % [pemain.global_position.x, pemain.global_position.y, bot._state])
	var sampai_gate := false
	for p in bot.bot_nav_lombong.lawatan:
		var q: Vector2 = p
		if absf(q.x - 141.0) <= 20.0 and q.y >= 108.0 and q.y <= 130.0:
			sampai_gate = true
	_semak(sampai_gate and gate.jumlah_digunakan >= 2,
		"G2: bot berjalan ke titik luar gate (141,~118) dan klik gate 2x (%d klik)" % gate.jumlah_digunakan)
	# G3: Bot di angkasa masuk semula ikut gate utama.
	pemain.global_position = Vector2(70.0, 80.0)
	bot._state = "angkasa"
	var masuk: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(false)
	_semak(masuk and bot._state == "base" and pemain.global_position.y > gate.global_position.y,
		"G3: bot masuk base ikut gate utama (pos %.0f,%.0f state=%s)" % [pemain.global_position.x, pemain.global_position.y, bot._state])
	# G4: Klik gate gagal tidak boleh dilapor selesai walaupun sampai kawasan gate.
	pemain.global_position = Vector2(-248.0, 312.0)
	bot._state = "base"
	bot.klik_berkesan = false
	gate.jumlah_digunakan = 0
	var gagal: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(true)
	var log_gagal := false
	for l in bot.log:
		var s := str(l)
		if s.find("GAGAL") >= 0 and s.find("keluar base") >= 0:
			log_gagal = true
	_semak(not gagal and bot._state == "base" and log_gagal,
		"G4: gate gagal pulangkan false, state kekal base, log GAGAL (%s)" % str(bot.log[bot.log.size() - 1] if not bot.log.is_empty() else ""))
	bot.queue_free()
	await get_tree().process_frame

func _uji_gate_dekat_pintu() -> void:
	var f := _bina_bot_gate()
	var bot: BotUji = f["bot"]
	var pemain: Node2D = f["pemain"]
	var gate: FakeGate = f["gate"]
	var nav_k := FakeNavStorageKongsi.new()
	bot.bot_nav_storage = nav_k
	pemain.global_position = Vector2(140.0, 209.0)
	bot._state = "base"
	gate.jumlah_digunakan = 0
	gate.player_in_range = false
	bot.klik_berkesan = true
	var ok: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(true)
	_semak(ok and bot._state == "angkasa" and pemain.global_position.y < gate.global_position.y - 4.0,
		"G5: bot dalam base dekat pintu (140,209) berjaya keluar gate (pos %.0f,%.0f state=%s)" % [
			pemain.global_position.x, pemain.global_position.y, bot._state])
	_semak(nav_k.lintas_panggilan >= 1 and gate.jumlah_digunakan >= 1,
		"G6: laluan A* kongsi dicuba dahulu, kemudian laluan klik gate alternatif berjaya (lintas=%d klik=%d)" % [
			nav_k.lintas_panggilan, gate.jumlah_digunakan])
	var ada_alt := false
	for l in bot.log:
		if str(l).find("cuba laluan gate alternatif") >= 0:
			ada_alt = true
			break
	_semak(ada_alt, "G7: log mencatat peralihan ke laluan gate alternatif")
	bot.queue_free()
	await get_tree().process_frame

func _bina_bot_resolver() -> Dictionary:
	var bot := BotUji.new()
	bot.name = "BotResolver"
	add_child(bot)
	var pemain := Node2D.new()
	pemain.name = "Pemain"
	bot.add_child(pemain)
	bot._pemain = pemain
	bot._gate = null
	bot.bot_nav_lombong.bot = bot
	bot.bot_input_lombong.bot = bot
	bot.bot_input_storage.bot = bot
	bot.bot_gate_storage = BOT_GATE_STORAGE.new(bot)
	return {"bot": bot, "pemain": pemain}

func _tambah_gate_resolver(bot: BotUji, pos: Vector2, nama: String) -> FakeGate:
	var g := FakeGate.new()
	g.name = nama
	bot.add_child(g)
	g.add_to_group("Pintu")
	g.global_position = pos
	return g

func _uji_resolver_gate() -> void:
	var f := _bina_bot_resolver()
	var bot: BotUji = f["bot"]
	var pemain: Node2D = f["pemain"]
	# Tambah gate utama dahulu supaya ujian benar-benar tidak ambil node pertama.
	var gate_utama := _tambah_gate_resolver(bot, Vector2(141.0, 186.0), "GateUtama")
	var gate_ast := _tambah_gate_resolver(bot, Vector2(-248.0, 392.0), "GateAsteroid")
	var nav := FakeNavKawasan.new()
	nav.asteroid_pusat = Vector2(-248.0, 392.0)
	nav.asteroid_jejari = 110.0
	nav.main_rect = Rect2(36.0, 116.0, 216.0, 216.0)
	bot.bot_nav_storage = nav
	pemain.global_position = Vector2(-248.0, 392.0)
	bot._state = "base"
	var terpilih: Node2D = bot.bot_gate_storage.cari_gate()
	_semak(terpilih == gate_ast and bot._gate == gate_ast,
		"R1: bot dalam base asteroid pilih gate asteroid, bukan gate utama")
	pemain.global_position = Vector2(141.0, 210.0)
	bot._state = "base"
	terpilih = bot.bot_gate_storage.cari_gate()
	_semak(terpilih == gate_utama and bot._gate == gate_utama,
		"R2: bot dalam base utama pilih gate utama")
	pemain.global_position = Vector2(0.0, 0.0)
	bot._state = "angkasa"
	terpilih = bot.bot_gate_storage.cari_gate(Vector2(-248.0, 392.0))
	_semak(terpilih == gate_ast,
		"R3: bot di angkasa pilih gate yang membawa ke destinasi asteroid")
	terpilih = bot.bot_gate_storage.cari_gate(Vector2(141.0, 210.0))
	_semak(terpilih == gate_utama,
		"R4: bot di angkasa pilih gate yang membawa ke destinasi base utama")
	# Gate asteroid terdekat tidak boleh dicapai -> cuba gate asteroid seterusnya.
	var gate_dekat := _tambah_gate_resolver(bot, Vector2(-244.0, 392.0), "GateAsteroidDekat")
	gate_dekat.boleh_dicapai = false
	gate_ast.global_position = Vector2(-230.0, 392.0)
	bot._gate = null
	gate_dekat.jumlah_digunakan = 0
	gate_ast.jumlah_digunakan = 0
	pemain.global_position = Vector2(-248.0, 392.0)
	bot._state = "base"
	var ok: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(true)
	_semak(ok and bot._gate == gate_ast and gate_ast.jumlah_digunakan >= 1 and gate_dekat.jumlah_digunakan == 0,
		"R5: gate terdekat tak dapat dicapai -> cuba gate sah seterusnya dalam kawasan sama (ok=%s gate=%s klik_dekat=%d klik_ast=%d)" % [
			str(ok), str(bot._gate), gate_dekat.jumlah_digunakan, gate_ast.jumlah_digunakan])
	bot.queue_free()
	await get_tree().process_frame

func _bina_bot_kawasan() -> Dictionary:
	var akar := Node2D.new()
	akar.name = "LevelKawasan"
	add_child(akar)
	var dinding := StaticBody2D.new()
	dinding.name = "GateWalls"
	akar.add_child(dinding)
	dinding.global_position = Vector2(320.0, 280.0)
	var saiz := Vector2(160.0, 110.0)
	var tebal := 16.0
	for spec in [
		[Vector2(0.0, -saiz.y * 0.5), Vector2(saiz.x, tebal)],
		[Vector2(0.0, saiz.y * 0.5), Vector2(saiz.x, tebal)],
		[Vector2(-saiz.x * 0.5, 0.0), Vector2(tebal, saiz.y)],
		[Vector2(saiz.x * 0.5, 0.0), Vector2(tebal, saiz.y)],
	]:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = spec[1]
		cs.shape = rs
		cs.position = spec[0]
		dinding.add_child(cs)
	var pintu := GateZonUji.new()
	pintu.name = "Doorway"
	akar.add_child(pintu)
	pintu.add_to_group("Pintu")
	pintu.global_position = Vector2(320.0, 225.0)
	var ast := Node2D.new()
	ast.name = "Asteroid"
	ast.add_to_group("Asteroid")
	akar.add_child(ast)
	ast.global_position = Vector2(640.0, 280.0)
	var grid := FakeGridKawasan.new()
	grid.name = "GridNavigasi"
	grid.add_to_group("GridNavigasi")
	ast.add_child(grid)
	grid.pusat_ast = ast.global_position
	grid.jejari_ast = 70.0
	var st_main := Node2D.new()
	st_main.name = "StorageBaseUtama"
	st_main.add_to_group("Storage")
	akar.add_child(st_main)
	st_main.global_position = Vector2(320.0, 280.0)
	var st_ast := Node2D.new()
	st_ast.name = "StorageAsteroid"
	st_ast.add_to_group("Storage")
	akar.add_child(st_ast)
	st_ast.global_position = Vector2(640.0, 280.0)
	var bot := BotUji.new()
	bot.name = "BotKawasan"
	akar.add_child(bot)
	var pemain := Node2D.new()
	pemain.name = "Pemain"
	bot.add_child(pemain)
	bot._pemain = pemain
	bot._level = akar
	bot._gate = pintu
	bot.bot_nav_storage = BOT_NAV_STORAGE.new(bot)
	bot.bot_storage = BOT_STORAGE.new(bot)
	return {"akar": akar, "bot": bot, "dinding": dinding, "pintu": pintu,
		"st_main": st_main, "st_ast": st_ast, "nav": bot.bot_nav_storage}

func _uji_kawasan_base_storage() -> void:
	var f := _bina_bot_kawasan()
	var bot: BotUji = f["bot"]
	var nav = f["nav"]
	var dinding: Node2D = f["dinding"]
	var pintu: Node2D = f["pintu"]
	var st_main: Node2D = f["st_main"]
	var pos_main := Vector2(320.0, 280.0)
	var pos_ast := Vector2(640.0, 280.0)
	_semak(nav.dalam_base_utama(pos_main) and nav.dalam_base_fizikal(pos_main),
		"K1: bot dalam base utama dikenali daripada nod dinding sebenar")
	_semak(nav.dalam_asteroid_fizik(pos_ast) and nav.dalam_base_fizikal(pos_ast)
			and not nav.dalam_base_utama(pos_ast),
		"K2: bot dalam base asteroid tidak dianggap dalam base utama")
	_semak(not nav.dalam_base_utama(Vector2(0.0, 0.0)) and not nav.dalam_base_fizikal(Vector2(0.0, 0.0)),
		"K3: ruang angkasa bukan kawasan base")
	var e = nav._e()
	_semak(e._pintu_permanen_boleh(pintu.global_position + Vector2(35.0, 40.0))
			and not e._pintu_permanen_boleh(pintu.global_position + Vector2(45.0, 0.0)),
		"K4: zon gate guna saiz Area2D sebenar node doorway (80x140), bukan pemalar 48x118")
	_semak(nav.dalam_base_utama(st_main.global_position) and nav.dalam_base_fizikal(st_main.global_position),
		"K5: storage dalam base utama dikesan dalam kawasan base utama")
	var senarai: Array = bot.bot_storage._cari_storage_asteroid()
	var ada_ast := false
	var ada_main := false
	for s in senarai:
		if (s as Node).name == "StorageAsteroid":
			ada_ast = true
		if (s as Node).name == "StorageBaseUtama":
			ada_main = true
	_semak(ada_ast and not ada_main,
		"K6: storage dalam base asteroid dikesan, storage base utama ditapis ikut kawasan sebenar")
	dinding.global_position = Vector2(500.0, 500.0)
	_semak(nav.dalam_base_utama(Vector2(500.0, 500.0)) and not nav.dalam_base_utama(pos_main),
		"K7: kawasan base ikut kedudukan nod dinding semasa, bukan koordinat tetap")
	f["akar"].queue_free()
	await get_tree().process_frame

func _bina_bot_main() -> Node:
	var bm = BOT_MAIN.new()
	bm.mod_npc = false
	bm.debug_bot = false
	var pemain := Node2D.new()
	pemain.name = "PemainUji"
	var st := FakeStatus.new()
	st.name = "StatusPemain"
	pemain.add_child(st)
	add_child(pemain)
	bm._pemain = pemain
	var en = FakeEnergy.new()
	en.nilai = 100.0
	bm.bot_energy = en
	var pl = FakePulih.new()
	bm.bot_pulih = pl
	var hm = FakeModul.new()
	hm.perlu = true
	bm.bot_modul_hunger = hm
	bm.bot_storage = null
	bm._storage_aktif = false
	return bm

func _uji_antiloop() -> void:
	var bm = _bina_bot_main()
	var now := Time.get_ticks_msec()
	# A1: Semua state disekat -> tidak menunggu, modul default kekal.
	bm._guard_sekat = {"mine": now + 20000, "hunger": now + 5000}
	bm._guard_sekat["energi"] = now + 15000
	bm._guard_sekat["pulih"] = now + 18000
	var pilih: String = bm._pilih_state()
	_semak(pilih != "menunggu" and pilih == "mine", "A1: semua state disekat pulangkan modul default mine (pilih=%s)" % pilih)
	# A2: Tenaga rendah tidak auto tukar ke energi; modul mine kekal.
	bm._state_bot = "mine"
	bm.bot_energy.nilai = 20.0
	bm._guard_sekat = {"mine": now + 20000, "energi": now + 15000}
	pilih = bm._pilih_state()
	_semak(pilih == "mine", "A2: tenaga rendah tidak lompat ke energi, modul mine kekal (pilih=%s)" % pilih)
	# A3: Perlu pulih tidak auto tukar ke pulih; modul mine kekal.
	bm.bot_energy.nilai = 100.0
	bm.bot_pulih.perlu = true
	bm._guard_sekat = {"mine": now + 20000, "pulih": now + 15000}
	pilih = bm._pilih_state()
	_semak(pilih == "mine", "A3: perlu pulih tidak lompat ke pulih, modul mine kekal (pilih=%s)" % pilih)
	# H1: Hunger basi (StatusPemain 94) tidak dipilih walaupun modul kata lapar.
	bm.bot_pulih.perlu = false
	bm.bot_modul_hunger.perlu = true
	bm._guard_sekat = {"mine": now + 20000}
	var perlu_h: bool = bm._perlu_hunger_bot()
	_semak(not perlu_h,
		"H1: hunger StatusPemain 94 tidak dianggap lapar (perlu_hunger_bot=%s)" % str(perlu_h))
	bm.queue_free()
	for c in bm.get_children():
		c.queue_free()
	await get_tree().process_frame

func _jalan() -> void:
	await _uji_gate()
	await _uji_gate_dekat_pintu()
	await _uji_resolver_gate()
	await _uji_kawasan_base_storage()
	await _uji_antiloop()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
