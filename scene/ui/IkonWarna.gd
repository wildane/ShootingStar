extends RefCounted

## Tukar satu tekstur ikon kepada SATU WARNA + glow, tanpa mengubah bentuk.
##
## Siluet ikon diambil daripada saluran alfa tekstur sumber. Setiap piksel
## berwarna `warna`, dan lapisan glow nipis ditambah di sekeliling siluet itu.
## Hasilnya dicache, jadi setiap tekstur+warna dijana SEKALI sahaja (bukan
## shader setiap bingkai).
##
## Guna:
##   const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
##   ikon.texture = IkonWarna.ikon(tekstur_kapal, IkonWarna.BIRU, "kapal_biru")

## Warna ikon: biru glow untuk Board/HP/Energy, oren glow untuk Exit.
const BIRU := Color(0.37, 0.83, 1.0, 1.0)
const OREN := Color(1.0, 0.69, 0.35, 1.0)

## Piksel glow di sekeliling siluet.
const JIDAR_GLOW: int = 3
## Kekuatan glow (0..1).
const ALFA_GLOW: float = 0.55

## PNG siap yang dijana oleh tools/jana_ikon_warna.gd. Ia dipakai hanya bila
## tekstur sumbernya ialah tekstur lalai (laluan sama), supaya ikon kapal jenis
## lain tetap dijana daripada PNG kapal itu sendiri.
const SIAP: Dictionary = {
	"kapal_biru": "res://scene/ui/ikon_kapal_biru.png",
	"kapal_oren": "res://scene/ui/ikon_kapal_oren.png",
	"hp_biru": "res://assets/ui/ikon_hp_biru.png",
	"tenaga_biru": "res://assets/ui/ikon_energy_biru.png",
	"pemain_biru": "res://scene/ui/ikon_pemain_biru.png",
	"inventori_biru": "res://scene/ui/ikon/butang_inventori_biru.png",
	"perabot_smelter": "res://scene/ui/ikon/perabot_smelter_biru.png",
	"perabot_kitchen": "res://scene/ui/ikon/perabot_kitchen_biru.png",
	"perabot_fabricator": "res://scene/ui/ikon/perabot_fabricator_biru.png",
	"perabot_storage": "res://scene/ui/ikon/perabot_storage_biru.png",
	"perabot_charging": "res://scene/ui/ikon/perabot_charging_biru.png",
	"perabot_inverter": "res://scene/ui/ikon/perabot_inverter_biru.png",
	"perabot_solar": "res://scene/ui/ikon/perabot_solar_biru.png",
	"perabot_research": "res://scene/ui/ikon/perabot_research_biru.png",
	"perabot_turret": "res://scene/ui/ikon/perabot_turret_biru.png",
	"perabot_factory": "res://scene/ui/ikon/perabot_factory_biru.png",
}

const SUMBER_LALAI: Dictionary = {
	"kapal_biru": "res://scene/level_3/build_system/Spaceship/spaceship.png",
	"kapal_oren": "res://scene/level_3/build_system/Spaceship/spaceship.png",
	"hp_biru": "res://assets/ui/ikon_hp.png",
	"tenaga_biru": "res://assets/ui/ikon_energy.png",
	"pemain_biru": "res://scene/astro/base_state_player.png",
	"inventori_biru": "res://scene/Inventory/Image_442.png",
	"perabot_smelter": "res://scene/level_3/build_system/smelter/smelter_sprite.png",
	"perabot_kitchen": "res://scene/level_3/build_system/kitchen_table/Image_423.png",
	"perabot_fabricator": "res://scene/level_3/build_system/fabricator/Image_873.png",
	"perabot_storage": "res://scene/level_3/build_system/storage/StorageIcon.svg",
	"perabot_charging": "res://scene/level_3/build_system/ChargingStation/ChargingStation.png",
	"perabot_inverter": "res://scene/level_3/build_system/PowerInverter/Image_127.png",
	"perabot_solar": "res://scene/level_3/build_system/SolarModule/Image_43.png",
	"perabot_research": "res://scene/level_3/build_system/research_table/Image_334.png",
	"perabot_turret": "res://scene/level_3/build_system/turret/TurretIcon.png",
	"perabot_factory": "res://scene/level_3/build_system/SpaceFactory/spac_factory_icon.png",
}

static var _cache: Dictionary = {}
## Pembilang untuk ujian: pastikan ikon perabot guna PNG siap, bukan jana()
## yang berat semasa prompt muncul.
static var jumlah_jana: int = 0


## Ikon berwarna + glow untuk tekstur ini. `jenis` hanya nama pengenalan cache
## dan pasangan fail siap (boleh kosong).
static func ikon(sumber: Texture2D, warna: Color, jenis: String = "") -> Texture2D:
	if sumber == null:
		return null
	var kunci: String = "%d|%s|%s" % [sumber.get_instance_id(), warna.to_html(), jenis]
	if _cache.has(kunci):
		return _cache[kunci]
	if not jenis.is_empty() and SIAP.has(jenis):
		var laluan: String = str(SIAP[jenis])
		# PNG siap hanya sah untuk tekstur lalai. Kapal lain dijana sendiri.
		var sumber_sama: bool = str(SUMBER_LALAI.get(jenis, "")) == sumber.resource_path
		if sumber_sama and ResourceLoader.exists(laluan):
			var teks = load(laluan)
			if teks is Texture2D:
				_cache[kunci] = teks
				return teks
	var hasil: Texture2D = jana(sumber, warna)
	_cache[kunci] = hasil
	return hasil


## Jana tekstur satu warna + glow daripada tekstur sumber. Bentuk ikon kekal
## kerana alfa sumber dikekalkan.
static func jana(sumber: Texture2D, warna: Color) -> Texture2D:
	jumlah_jana += 1
	var asal: Image = sumber.get_image()
	if asal == null:
		return sumber
	var img: Image = asal.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var lebar: int = img.get_width()
	var tinggi: int = img.get_height()
	if lebar <= 0 or tinggi <= 0:
		return sumber
	var jidar: int = JIDAR_GLOW
	var alfa := PackedByteArray()
	alfa.resize(lebar * tinggi)
	for y in range(tinggi):
		for x in range(lebar):
			alfa[y * lebar + x] = img.get_pixel(x, y).a8

	var hasil_lebar: int = lebar + jidar * 2
	var hasil_tinggi: int = tinggi + jidar * 2
	var hasil: Image = Image.create(hasil_lebar, hasil_tinggi, false, Image.FORMAT_RGBA8)
	for y in range(hasil_tinggi):
		var sy: int = y - jidar
		for x in range(hasil_lebar):
			var sx: int = x - jidar
			var teras: int = 0
			# Cahaya ikut kecerahan piksel asal, jadi butiran dalam siluet
			# (contoh kokpit kapal) masih kelihatan, bukan blok rata.
			var luma: float = 1.0
			if sx >= 0 and sx < lebar and sy >= 0 and sy < tinggi:
				teras = alfa[sy * lebar + sx]
				var asal_piksel: Color = img.get_pixel(sx, sy)
				luma = 0.299 * asal_piksel.r + 0.587 * asal_piksel.g + 0.114 * asal_piksel.b
			var glow: int = 0
			if teras < 255:
				# Alfa tertinggi dalam lingkungan glow = bayang lembut.
				var y0: int = maxi(0, sy - jidar)
				var y1: int = mini(tinggi, sy + jidar + 1)
				var x0: int = maxi(0, sx - jidar)
				var x1: int = mini(lebar, sx + jidar + 1)
				for gy in range(y0, y1):
					for gx in range(x0, x1):
						var a: int = alfa[gy * lebar + gx]
						if a > glow:
							glow = a
			var a_teras: float = float(teras) / 255.0
			var a_glow: float = float(glow) / 255.0 * ALFA_GLOW
			var a_akhir: float = clampf(a_teras + a_glow * (1.0 - a_teras), 0.0, 1.0)
			# Teras ikut kecerahan asal (0.55..1.0), glow kekal warna penuh.
			var terang: float = clampf(0.55 + 0.45 * luma, 0.55, 1.0)
			hasil.set_pixel(x, y, Color(
				clampf(warna.r * terang, 0.0, 1.0),
				clampf(warna.g * terang, 0.0, 1.0),
				clampf(warna.b * terang, 0.0, 1.0),
				a_akhir))
	return ImageTexture.create_from_image(hasil)
