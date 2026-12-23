extends Node2D

## Ujian optimasi snapshot server:
## - Registry kumpulan (_nod_musuh_semua) sama set dengan imbasan find_children lama.
## - Node luar dunia / bukan Node2D / group lain tidak termasuk.
## - Kesan mati hanya dihantar sekali untuk musuh yang layak.

class MusuhPalsu extends Node2D:
	var hp: int = 5
	var velocity: Vector2 = Vector2.ZERO
	var sedang_mati: bool = false
	var is_dying: bool = false
	var is_panicking: bool = false
	var is_fleeing: bool = false

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _lama_senarai(dunia: Node) -> Array:
	var hasil: Array = []
	for nod in dunia.find_children("*", "", true, false):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if not (nod.is_in_group("enemy") or nod.is_in_group("Lebah")):
			continue
		hasil.append(nod)
	return hasil

func _kunci_set(arr: Array) -> Dictionary:
	var d: Dictionary = {}
	for n in arr:
		d[(n as Node).get_instance_id()] = true
	return d

func _jalan() -> void:
	var srv = load("res://server/server_musuh.gd").new()
	add_child(srv)
	var dunia := Node2D.new()
	dunia.name = "DuniaUji"
	add_child(dunia)
	srv.set("_dunia", dunia)
	srv.set("_klien", {})
	var a := MusuhPalsu.new(); a.add_to_group("enemy"); dunia.add_child(a)
	var b := MusuhPalsu.new(); b.add_to_group("Lebah"); dunia.add_child(b)
	var c := MusuhPalsu.new(); c.add_to_group("enemy"); c.add_to_group("Lebah"); dunia.add_child(c) # dedupe
	var anak := Node2D.new(); anak.add_to_group("enemy"); a.add_child(anak) # anak dalam dunia
	var luar := MusuhPalsu.new(); luar.add_to_group("enemy"); add_child(luar) # luar dunia
	var bukan2d := Node.new(); bukan2d.add_to_group("enemy"); dunia.add_child(bukan2d)
	var lain := MusuhPalsu.new(); lain.add_to_group("Storage"); dunia.add_child(lain)
	await get_tree().process_frame
	var lama := _lama_senarai(dunia)
	var baru: Array = srv.call("_nod_musuh_semua")
	var set_lama := _kunci_set(lama)
	var set_baru := _kunci_set(baru)
	_semak(baru.size() == lama.size() and baru.size() == 4,
		"1: bilangan calon musuh sama (%d/%d)" % [baru.size(), lama.size()])
	_semak(set_baru == set_lama, "2: set nod sama dengan imbasan lama (tiada luar/bukan Node2D)")
	_semak(not set_baru.has(luar.get_instance_id()) and not set_baru.has(bukan2d.get_instance_id())
		and not set_baru.has(lain.get_instance_id()),
		"3: node luar dunia, bukan Node2D dan group lain dikecualikan")
	# Carian id menggunakan registry yang sama.
	a.set_meta("id_net", 77)
	_semak(srv.call("_cari_musuh_node", 77) == a, "4: carian id musuh melalui registry berjaya")
	# Kesan mati: hanya sekali, hanya enemy/Lebah dalam dunia.
	a.sedang_mati = true
	b.sedang_mati = true
	luar.sedang_mati = true
	srv.call("_kemas_kini_musuh_mati")
	await get_tree().process_frame
	_semak(a.has_meta("mati_event_dihantar") and b.has_meta("mati_event_dihantar"),
		"5: kesan mati dihantar untuk musuh dalam dunia")
	_semak(not luar.has_meta("mati_event_dihantar"),
		"6: kesan mati tidak dihantar untuk musuh luar dunia")
	a.set_meta("mati_event_dihantar", true)
	var bil_sebelum: int = int(srv.get("_id_musuh"))
	srv.call("_kemas_kini_musuh_mati")
	_semak(int(srv.get("_id_musuh")) == bil_sebelum, "7: kesan mati tidak dihantar dua kali")
	srv.queue_free()
	await get_tree().process_frame
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
