extends RefCounted

## Item yang sudah dibuang dari game. Entri lama dalam save/data MP dibuang
## dengan selamat semasa load supaya tiada item hantu atau save rosak.

const ID_SPACE_SUIT: String = "item_0037"
const DIBUANG: Array = [ID_SPACE_SUIT]

static func dibuang(id_item: String) -> bool:
	return DIBUANG.has(str(id_item))

## Buang entri item dibuang daripada senarai inventori/simpanan di tempatnya.
## Pulangkan true kalau ada entri dibuang.
static func bersih_senarai(senarai) -> bool:
	if typeof(senarai) != TYPE_ARRAY:
		return false
	var arr: Array = senarai
	var berubah: bool = false
	for i in range(arr.size() - 1, -1, -1):
		var e = arr[i]
		if typeof(e) == TYPE_DICTIONARY and dibuang(str((e as Dictionary).get("id", ""))):
			arr.remove_at(i)
			berubah = true
	return berubah

## Buang kunci equipment lama (contoh "suit") daripada kamus data pemain.
static func bersih_kunci(data: Dictionary, kunci: Array) -> bool:
	var berubah: bool = false
	for k in kunci:
		if data.has(k):
			data.erase(k)
			berubah = true
	return berubah
