#!/usr/bin/env bash
# Bot pemain PC (headless) yang melombong secara berkitar di multiplayer.
cd /home/wildan/Godot/shooting-star || exit 1
while true; do
	/home/wildan/Downloads/Godot_v4.7.2-stable_linux.x86_64 --headless --path /home/wildan/Godot/shooting-star res://tests/bot_pemain_lombong.tscn -- --url=ws://127.0.0.1:8765
	echo "[mula_bot_lombong] bot keluar, mula semula dalam 5 saat"
	sleep 5
done
