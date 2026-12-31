extends "res://bot/nav/BotNavModul.gd"

## Adaptor nav storage. Enjin kongsi: bot/nav/BotNav.gd.

func _init(b: Node, enjin = null) -> void:
	super(b, "storage", enjin)

func _sumber_modul() -> String:
	return "storage"

func grid() -> Node:
	return _e().grid()

func ada_grid() -> bool:
	return _e().ada_grid()

func perlu_pintu_untuk(sasaran: Vector2) -> bool:
	return _e().perlu_pintu_untuk(sasaran)

func sasaran_storage_dalam() -> Vector2:
	return _e().sasaran_storage_dalam()

func discover_storage() -> Array:
	return _e().discover_storage()

func storage_ditemui() -> Dictionary:
	return _e().storage_ditemui()

func debug_selesai_pintu() -> void:
	_e().debug_selesai_pintu()

func dalam_base_fizikal(c: Vector2) -> bool:
	return _e().dalam_base_fizikal(c)

func dalam_base_utama(c: Vector2) -> bool:
	return _e().dalam_base_utama(c)

func dalam_base_tertutup(c: Vector2) -> bool:
	return _e().dalam_base_tertutup(c)

func dalam_asteroid_fizik(c: Vector2) -> bool:
	return _e().dalam_asteroid_fizik(c)

func ada_asteroid() -> bool:
	return _e().ada_asteroid()

func calon_pintu_semua() -> Array:
	return _e().calon_pintu_semua()

func cari_pintu(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true, pilihan: Vector2 = Vector2.INF) -> Dictionary:
	return _e().cari_pintu(sasaran, ke_dalam, pilihan)

func dua_sisi_pintu(pusat: Vector2, sasaran: Vector2 = Vector2.INF) -> Dictionary:
	return _e().dua_sisi_pintu(pusat, sasaran)

func titik_luar_pintu(sasaran: Vector2 = Vector2.INF) -> Vector2:
	return _e().titik_luar_pintu(sasaran)

func titik_dalam_pintu(sasaran: Vector2 = Vector2.INF) -> Vector2:
	return _e().titik_dalam_pintu(sasaran)

func _sel_boleh_lalu(g: Node, sel: Vector2i, guna_door: bool = false) -> bool:
	return _e()._sel_boleh_lalu(g, sel, guna_door)

func gerak_arah(arah: Vector2, saat: float) -> float:
	return _e().gerak_arah(arah, saat)

func jalan_ke(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	return await _e().jalan_ke(sasaran, julat, maks_saat, label)

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	return await _e().jalan_grid_storage(sasaran, julat, maks_saat, label, berhenti_gate)

func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
	var o: Dictionary = opsyen.duplicate()
	if not o.has("mod"):
		o["mod"] = "storage"
	return await _e().pergi_ke(sasaran, o)

func walkable(t: Vector2i, size: int, use_dynamic: bool) -> bool:
	return _e().walkable(t, size, use_dynamic)

func boleh_capai(sasaran: Vector2) -> bool:
	return _e().boleh_capai(sasaran)

func jalan_lurus_4arah(sasaran: Vector2, julat: float = 6.0, maks_saat: float = 4.0, label: String = "") -> bool:
	return await _e().jalan_lurus_4arah(sasaran, julat, maks_saat, label)

func lintas_pintu(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true, maks_saat: float = 16.0, pilihan: Vector2 = Vector2.INF) -> bool:
	return await _e().lintas_pintu(sasaran, ke_dalam, maks_saat, pilihan)

func laluan_keluar_alt(sasaran: Vector2, maks_saat: float = 8.0) -> bool:
	return await _e().laluan_keluar_alt(sasaran, maks_saat)

func jalan_masuk_asteroid(sasaran: Vector2 = Vector2.INF, maks_saat: float = 45.0) -> bool:
	return await _e().jalan_masuk_asteroid(sasaran, maks_saat)
