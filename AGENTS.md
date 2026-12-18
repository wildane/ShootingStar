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
- Ujian bot mesti guna server ujian sendiri di port lain, bukan 8765 (server hidup). Guna port 8899 kalau ia bebas; kalau 8899 sedang digunakan (contoh oleh ujian server chat lain yang tengah jalan), guna port lain seperti 8900 dengan salinan JSON `/tmp` yang berasingan.
- Bot dijalankan dengan `--url=ws://127.0.0.1:<port ujian>`. Jangan sekali-kali uji bot pada port 8765 dengan data hidup.
- Semakan parse ringan sudah cukup untuk perubahan yang tidak ubah logik bot; ujian jalan penuh guna port ujian bila logik bot berubah.
- Multiplayer mesti tiru logik singleplayer bulat-bulat (collision, jarak, HP setiap ketukan, drop, masa, kesan). Jangan jalan pintas. Server authoritatif.
- Jangan ubah logik singleplayer. Pengecualian: Storage multiplayer tak link ke perabot, pemain kena ambil manual ke bag dulu untuk craft.
- Bot guna input pemain sebenar (WASD, klik), jangan set posisi atau teleport. Jangan ubah logik game, gate atau singleplayer, hanya `tests/bot_main.gd`. Logik bot yang dah berfungsi jangan dikacau. Ikut 3 meteor setiap lawatan, energy 50 ke bawah pergi charger hingga 100, energy 0 duduk sampai 30.
- Jangan tukar model chat kecuali Wildan minta.
