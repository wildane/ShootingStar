# AGENTS.md — SHOOTINGSTAR
- Semua ciri multiplayer mesti tiru logik single player bulat-bulat: collision sentuh, jarak, HP setiap ketukan, kadar, drop item, masa, kesan.
- Jangan cipta logik atau jalan pintas berasingan untuk multiplayer. Guna kod/peraturan single player yang sama.
- Server pemilik keadaan dikongsi (HP meteorit, spawn, posisi, musuh). Klien papar dan hantar tindakan pemain.
- Satu ketukan sah = satu drop. Jangan proses ketukan dua kali (sentuhan tempatan + mesej server).
- Bot guna input pemain sebenar (WASD, klik), tak ubah posisi terus.
- Jangan ubah logik single player melainkan untuk samakan dengan multiplayer.
- Semakan parse ringan sahaja untuk perubahan yang tak ubah logik bot; ujian jalan penuh guna port ujian bila logik bot berubah. Wildan uji sendiri di Xogot.
- Satu commit dan satu push SSH `origin main` tanpa force selepas siap; `git status --short` kosong. Restart `shootingstar-server.service` dan `shootingstar-bot.service`, sahkan active.

## Arahan general
- Balas dalam Bahasa Melayu. Mesej commit dalam Bahasa Melayu.
- Satu commit dan satu push sahaja, di akhir bila kerja siap (kecuali arahan lain untuk sesuatu kerja tertentu). Push SSH ke `origin main`, tanpa force. `git status --short` mesti kosong selepas push. Balasan ringkas: hash commit, apa yang berubah, apa yang perlu dicuba di iPhone.
- Ujian headless sahaja, tak perlu tangkapan skrin visual; Wildan uji sendiri dalam Xogot pada iPhone.
- Ujian server mesti guna port 8899 dengan salinan JSON dalam `/tmp`. Jangan sentuh port 8765 (server hidup) atau data sebenar server.
- Ujian bot sentiasa guna port 8900 (server ujian sendiri dengan salinan JSON `/tmp` berasingan) dan dijalankan dengan `--url=ws://127.0.0.1:8900`. Tak perlu semak port bebas; terus guna port yang ditetapkan.
- Jangan sekali-kali guna port 8765 untuk ujian (server hidup dan data sebenar).
- Semakan parse ringan cukup untuk perubahan bukan logik; ujian jalan penuh guna port ujian bila logik bot berubah.
- Multiplayer mesti tiru logik singleplayer bulat-bulat (collision, jarak, HP setiap ketukan, drop, masa, kesan). Jangan jalan pintas. Server authoritatif.
- Jangan ubah logik singleplayer. Pengecualian: Storage multiplayer tak link ke perabot, pemain kena ambil manual ke bag dulu untuk craft.
- Bot guna input pemain sebenar (WASD, klik), jangan set posisi atau teleport. Jangan ubah logik game, gate atau singleplayer. Logik bot yang dah berfungsi jangan dikacau. Ikut 3 meteor setiap lawatan, energy 50 ke bawah pergi charger hingga 100, energy 0 duduk sampai 30.
- Kerja bot (chat bot) hanya boleh edit fail dalam kawasan bot: `bot/` (termasuk subfolder `lombong/` dan `smelter/`), `bot/bot_main.gd`, `bot/bot_main.tscn`. Jangan edit fail lain dalam repo, termasuk kod game, `server/`, `AGENTS.md` (kecuali diarahkan khas) atau fail chat server. Kalau nampak perubahan di luar kawasan bot, jangan sentuh dan laporkan kepada Wildan.

## Elak regresi (bug baru pada feature lama)
- Sebelum ubah, cari semua kod/fail yang dikongsi atau dipakai bersama. Contoh: panel inventory Player/Ship/Storage/Bag guna skrip yang sama; SaveManager; sistem shortcut; laluan multiplayer (MP). Ubah minimum sahaja. Jangan refactor dan jangan ubah logik yang tidak berkaitan.
- Senaraikan feature lain yang guna kod atau fail yang sama sebelum buat perubahan. Semak kesan sampingan pada setiap feature itu.
- Wajib jalankan ujian regresi untuk SEMUA sistem yang berkaitan dengan kod atau fail yang diubah — bukan feature baru sahaja. Contoh senarai di atas cuma contoh yang sering dikongsi; jangan terhad kepada senarai pendek. Contohnya: combat/Gun/peluru, mob/AI/Husk, craft dan build, mining/harvest, audio, UI/panel, save/load, shortcut, equipment, bot, SP dan MP. Jika feature yang terkesan belum ada ujian, tambah ujian headless untuknya.
- Semak singleplayer (SP) dan multiplayer (MP) kekal sama. Multiplayer mesti guna logik singleplayer yang sama.
- Dalam laporan akhir, senaraikan: fail yang diubah, ujian yang dijalankan dan lulus, serta risiko regresi yang tidak dapat diuji.
- Jangan tukar model chat kecuali Wildan minta.
