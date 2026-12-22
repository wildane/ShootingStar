extends Node

const M1 := preload("res://bot/BotModulOverweight.gd")
const M2 := preload("res://bot/BotModulHunger.gd")
const M3 := preload("res://bot/BotModulThirsty.gd")

func _ready() -> void:
	print("[Ujian] Modul bot baharu berjaya dimuat.")
	print("LULUS=true")
	get_tree().quit()