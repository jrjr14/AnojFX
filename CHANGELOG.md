# Changelog

## 0.2.0

### Baru
- Kait untuk game di `AnojFX.start` dan `AnojFX.hooks`: `color`, `shake`, `amount`, `visible`, `soundGroup`.
- Attribute `Accent = true` di template: objek itu diwarnai dengan warna dari kait `color`.
- `fx:accent()` mengembalikan warna aksen pemilik efek.
- `fx:light(posisi, { accent = true })` memakai warna aksen.
- `fx.latency`: berapa detik paket efek pemain lain terlambat.
- Opsi efek `maxDelay` (default 1,5 detik) dan opsi `start` `maxDelay`: efek pemain lain yang tiba terlalu telat dilewati.
- Opsi efek `allowCharacter`.

### Berubah
- Server menolak `params.character` yang bukan karakter milik pengirim, kecuali efek memakai `allowCharacter = true`. Efek yang sengaja memutar di NPC atau target harus menambahkan opsi ini.
- Setiap paket replikasi membawa `params.sent` (waktu server). Key `sent` sekarang dipakai AnojFX.
- `fx:burst` tanpa jumlah ikut dikalikan kait `amount`.

### Diperbaiki
- Cache pencarian aset tidak lagi memakai tabel lemah dengan Instance sebagai kunci, yang membuat cache sering kosong. Entri dihapus saat folder asetnya di-`Destroy`.

## 0.1.1
- Tautan `repository` dan `homepage` di `wally.toml`.

## 0.1.0
- Rilis pertama.
