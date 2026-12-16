# AGENTS.md — SHOOTINGSTAR
- Semua ciri multiplayer mesti tiru logik single player bulat-bulat: collision sentuh, jarak, HP setiap ketukan, kadar, drop item, masa, kesan.
- Jangan cipta logik atau jalan pintas berasingan untuk multiplayer. Guna kod/peraturan single player yang sama.
- Server pemilik keadaan dikongsi (HP meteorit, spawn, posisi, musuh). Klien papar dan hantar tindakan pemain.
- Satu ketukan sah = satu drop. Jangan proses ketukan dua kali (sentuhan tempatan + mesej server).
- Bot guna input pemain sebenar (WASD, klik), tak ubah posisi terus.
- Jangan ubah logik single player melainkan untuk samakan dengan multiplayer.
- Jangan jalankan ujian headless panjang atau ujian pemerhati. Semakan parse ringan sahaja. Wildan uji sendiri di Xogot.
- Satu commit dan satu push SSH `origin main` tanpa force selepas siap; `git status --short` kosong. Restart `shootingstar-server.service` dan `shootingstar-bot.service`, sahkan active.
