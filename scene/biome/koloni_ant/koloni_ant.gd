extends Node2D

## Biome Koloni Ant (Part 1): asas biome sahaja.
## Semua kandungan (tanah, had biome, sarang, pintu terowong dan semut)
## berada dalam koloni_ant.tscn supaya mudah dialih. Posisi biome dalam
## dunia ditetapkan pada node root instans dalam level_3.tscn.
## Belum ada serangan, HP atau drop.

@export var saiz_biome: float = 3000.0
@export var jejari_jalan: float = 150.0


func _ready() -> void:
	add_to_group("BiomeKoloniAnt")
