extends RefCounted

## Logik kongsi SP & MP untuk Magnetic Shield (item_0014) sebagai attachment.
## Shield mesti berada dalam slot Attachment untuk berfungsi. Setiap serangan
## mob yang disekat menolak 1 durability (maks 10). Serangan <= 5 diserap
## sepenuhnya; serangan > 5 hanya menyerap 5, baki masuk sebagai serangan mob
## biasa. Durability 0 tidak lagi berfungsi dan item kekal dalam slot.

const ID_SHIELD: String = "item_0014"
const SLOT: String = "attachment"
const NAMA: String = "Magnetic Shield"
const IKON_PATH: String = "res://scene/Item/0014MagneticShield/Image_shield.png"
const SCENE_PATH: String = "res://scene/Item/0014MagneticShield/MagneticShield.tscn"
const DURA_MAKS: int = 10
const SERAP_MAKS: float = 5.0

static func adalah(id_item: String) -> bool:
	return id_item == ID_SHIELD

## Benar bila shield berfungsi (id betul dan durability > 0).
static func aktif(id_item: String, durability: int) -> bool:
	return adalah(id_item) and durability > 0

## Kira satu serangan mob terhadap shield berdura `dura`.
## Pulangkan {diserap, baki, dura, perisai}. `perisai` true bila shield
## menyekat serangan ini (durability ditolak 1).
static func serap(jumlah: float, dura: int) -> Dictionary:
	var j: float = maxf(jumlah, 0.0)
	var d: int = clampi(dura, 0, DURA_MAKS)
	if j <= 0.0 or d <= 0:
		return {"diserap": 0.0, "baki": j, "dura": d, "perisai": false}
	var diserap: float = minf(j, SERAP_MAKS)
	return {"diserap": diserap, "baki": j - diserap, "dura": maxi(d - 1, 0), "perisai": true}
