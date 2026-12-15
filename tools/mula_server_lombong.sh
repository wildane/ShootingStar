#!/usr/bin/env bash
# Mulakan server multiplayer headless untuk ujian bot. Restart magic: bila
# pendingin ini disambung semula (contoh selepas bot keluar), ia keluar.
while true; do
	/home/wildan/Downloads/Godot_v4.7.2-stable_linux.x86_64 --headless --path /home/wildan/Godot/shooting-star res://server/server.tscn -- --port=8765
	echo "[mula_server_lombong] server keluar, mula semula dalam 5 saat"
	sleep 5
done
