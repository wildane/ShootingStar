class_name ButangKeluar
extends RefCounted

## Utiliti butang Exit untuk build desktop (window/Linux/desktop).
## Tidak dipaparkan dalam Web, iOS atau Android.

const OS_DESKTOP := ["Linux", "Windows", "macOS", "FreeBSD"]

static func ialah_desktop(nama_os: String = "") -> bool:
	# Ulang-alik OS sebenar untuk kesan web/iOS/Android walaupun nama OS diubah.
	if OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android"):
		return false
	var nama := nama_os if nama_os != "" else OS.get_name()
	return nama in OS_DESKTOP

## Tutup app dengan bersih: autosave SP (jika dalam level), putuskan rangkaian
## MP, kemudian keluar. benar_benar=false untuk ujian tanpa menutup proses.
static func keluar_bersih(pokok: SceneTree, benar_benar: bool = true) -> void:
	if pokok == null:
		return
	var akar := pokok.root
	if akar != null:
		var sm := akar.get_node_or_null("SaveManager")
		if sm != null and sm.has_method("semak_dan_auto_save"):
			sm.call("semak_dan_auto_save")
		var nm := akar.get_node_or_null("NetworkManager")
		if nm != null and nm.has_method("putuskan"):
			nm.call("putuskan")
	if benar_benar:
		pokok.quit()
