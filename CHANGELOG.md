# Changelog

## 0.3.0

### Baru
- Type publik: `Context`, `Definition`, `Handle`, `StartOptions`, `Params`, `Target`, `MotionHandle`, `ShakeHandle`. `AnojFX.effect` memberi type pada `fx`, jadi editor menyarankan semua method dan opsinya.
- `maxActive` (default 64): batas efek yang jalan bersamaan di satu client. Kalau penuh, efek pemain lain dilewati, dan efek milik sendiri menghentikan efek pemain lain yang paling lama.
- Pool part untuk `fx:light`, `fx:rocks` (tanpa `template`), dan `fx:debris`, diatur dengan `poolSize` (default 64) dan `AnojFX.Pool`.
- `AnojFX.lockCamera(alasan)` dan kait `camera(player, params, name, owner)` untuk mencegah efek menggerakkan kamera saat cutscene atau UI game.
- Opsi `accent = true` di `fx:highlight`, `fx:crack`, `fx:shockwave`, dan `fx:bubble`.
- Kait `visible` menerima argumen keempat `owner`.
- `AnojFX.hooks` juga menerima `maxDelay`, `maxActive`, dan `poolSize`.
- `AnojFX.version`.
- Tes unit di folder `tests` dan `test.project.json`.

### Berubah
- Kait `amount` sekarang juga mengalikan `Rate` emitter kontinu, emitter `EmitDuration`, dan `fx:start`. `0` mematikan emitter itu. `Rate` aslinya disimpan di attribute `AnojFXBaseRate`.
- `fx:play` dan `fx:start` menerapkan kait `color` dan `soundGroup` pada objek yang tidak dibuat lewat `fx:spawn`.
- Kunci kamera dan kait `camera` tidak memengaruhi shake. Shake bisa dimatikan per efek dengan `shake = false`.
- Semua pesan `warn` dan `error` dalam bahasa Inggris.

### Diperbaiki
- Tween dengan easing tambahan tidak lagi memakai tabel lemah dengan Instance sebagai kunci, sehingga tween baru selalu mengambil alih properti yang sama.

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
