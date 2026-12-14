class_name KunciMenuSentuh
extends RefCounted

## Menahan sentuhan pembuka menu daripada menekan butang di dalam menu itu.
##
## Node._input berjalan SEBELUM input GUI. Jadi bila ketukan membuka menu di
## dalam _input, menu itu sudah kelihatan semasa event yang sama dihantar ke
## Control. Ketukan yang sama boleh terus menekan butang di bawah jari,
## contohnya butang Close, lalu menu tertutup semula selepas dibuka.
##
## kunci() mematikan input semua Control dalam menu serta-merta: mouse_filter
## jadi IGNORE, jadi tiada butang menerima sentuhan itu. Input dilepaskan
## semula pada bingkai berikutnya, selepas sentuhan itu habis diproses. Ini
## tiada kaitan dengan jeda masa dan tidak melambatkan ketukan lain.
## Nilai disabled butang tidak disentuh, jadi logik menu tidak terganggu.


## Kunci semua Control dalam menu untuk baki bingkai ini.
static func kunci(menu: Control) -> void:
	if menu == null or not is_instance_valid(menu):
		return
	var simpan: Array = []
	_kunci_anak(menu, simpan)
	_lepas_bingkai_depan(menu, simpan)


## Benar bila posisi skrin ini berada di dalam menu yang sedang terbuka.
## Ketukan begini milik GUI, bukan milik objek dunia di belakangnya.
static func dalam_menu(menu: Control, pos: Vector2) -> bool:
	if menu == null or not is_instance_valid(menu):
		return false
	if not menu.visible:
		return false
	return menu.get_global_rect().has_point(pos)


static func _kunci_anak(nod: Node, simpan: Array) -> void:
	for anak in nod.get_children():
		if anak is Control:
			var kawalan := anak as Control
			simpan.append([kawalan, kawalan.mouse_filter])
			kawalan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_kunci_anak(anak, simpan)


static func _lepas_bingkai_depan(menu: Control, simpan: Array) -> void:
	var pokok := menu.get_tree()
	if pokok == null:
		return
	await pokok.process_frame
	for item in simpan:
		var kawalan = item[0]
		if not is_instance_valid(kawalan):
			continue
		kawalan.mouse_filter = item[1]
