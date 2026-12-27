extends Node

## Autoload SkillManager: pemegang data skill pemain tempatan (SP dan cermin MP).
## Server MP pemilik nilai rasmi; klien MP hanya memakai data daripada
## mesej skill_sync. SP/SaveManager guna fungsi Skill.gd yang sama.

const SkillRef := preload("res://scene/Skill/Skill.gd")

signal skill_berubah

var data: Dictionary = {}

func _ready() -> void:
	data = SkillRef.lalai()

func reset() -> void:
	data = SkillRef.lalai()
	skill_berubah.emit()

func pakai(data_baru) -> void:
	data = SkillRef.normalis_data(data_baru)
	skill_berubah.emit()

func data_simpan() -> Dictionary:
	return data.duplicate(true)

func level(id: String) -> int:
	return SkillRef.level(data, id)

func xp(id: String) -> int:
	return SkillRef.xp(data, id)

func efek(kunci: String) -> float:
	return SkillRef.nilai(data, kunci)

func darab(kunci: String) -> float:
	return SkillRef.darab(data, kunci)

func kadar_masa(kunci: String) -> float:
	return SkillRef.kadar_masa(data, kunci)

func teks_efek(id: String) -> String:
	return SkillRef.teks_efek(data, id)

func teks_milestone(id: String) -> String:
	return SkillRef.teks_milestone(data, id)

func tanda() -> String:
	return SkillRef.tanda(data)

func adalah_mp_klien() -> bool:
	var nm = get_node_or_null("/root/NetworkManager")
	if nm == null:
		return false
	return bool(nm.aktif) and not bool(nm.mod_server)

## Beri XP untuk satu aksi. Dalam MP klien, XP diberi server; klien tidak
## menambah tempatan. SP dan server guna SkillRef.catat yang sama.
func tambah_aksi(aksi: String, jumlah: int = 1, kunci_tambahan: String = "") -> bool:
	if adalah_mp_klien():
		return false
	var ubah: bool = SkillRef.catat(data, aksi, jumlah, kunci_tambahan)
	if ubah:
		skill_berubah.emit()
	return ubah

## Tambah kaunter sahaja (detik vakum/jarak) tanpa XP terus.
func tambah_kaunter(id: String, kunci: String, jumlah: int = 1) -> bool:
	if adalah_mp_klien():
		return false
	var ubah: bool = SkillRef.catat_kaunter(data, id, kunci, jumlah)
	if ubah:
		skill_berubah.emit()
	return ubah
