# AnojFX — Framework VFX Roblox

AnojFX adalah framework untuk membuat VFX skill dan cutscene di Roblox. Kamu cukup menulis **apa yang terjadi**. Urusan membersihkan objek, mengembalikan kamera, sinkronisasi ke pemain lain, cooldown, dan error ditangani AnojFX.

- Satu modul, tanpa dependency luar.
- Semua objek yang dibuat lewat `fx` otomatis dibersihkan saat efek selesai, termasuk saat dihentikan paksa atau saat terjadi error.
- Timing partikel diatur lewat attribute di Studio (`EmitCount`, `EmitDelay`, `EmitDuration`).
- Kamera dan efek layar hanya berlaku untuk pemilik efek. Pemain lain tetap melihat partikelnya.

## Instalasi

### Lewat Wally (project Rojo)

Tambahkan ke `wally.toml` project kamu:

```toml
[dependencies]
AnojFX = "jrjr14/anojfx@0.3.0"
```

Lalu jalankan:

```
wally install
```

Petakan folder `Packages` ke ReplicatedStorage di `default.project.json`:

```json
"ReplicatedStorage": {
  "Packages": { "$path": "Packages" }
}
```

Di kode, AnojFX ada di `ReplicatedStorage.Packages.AnojFX`.

### Lewat file model (.rbxm)

1. Unduh `AnojFX.rbxm` dari [halaman rilis](https://github.com/jrjr14/AnojFX/releases/latest).
2. Di Studio, klik kanan `ReplicatedStorage` → **Insert from File...** → pilih `AnojFX.rbxm`.

Di kode, AnojFX ada di `ReplicatedStorage.AnojFX`.

## Struktur yang disarankan

```
ReplicatedStorage
├─ Packages.AnojFX  (atau ReplicatedStorage.AnojFX kalau pakai .rbxm)
├─ AnojFXEffects         ← SATU ModuleScript = SATU efek
└─ AnojFXAssets          ← template VFX (Part/Model berisi Particle, Beam, Sound)
ServerScriptService
└─ AnojFXServer          ← AnojFX.start di server
StarterPlayerScripts
└─ AnojFXClient          ← AnojFX.start di client + daftar folder aset
```

Nama folder `AnojFXEffects` dan `AnojFXAssets` bebas. Yang penting folder itu diberikan ke `AnojFX.start` dan `AnojFX.addAssets`.

## Mulai cepat

Contoh di bawah memakai jalur Wally. Kalau memakai `.rbxm`, ganti `ReplicatedStorage.Packages.AnojFX` dengan `ReplicatedStorage.AnojFX`.

### 1. Server: `ServerScriptService/AnojFXServer` (Script)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnojFX = require(ReplicatedStorage.Packages.AnojFX)

AnojFX.start({
	effects = ReplicatedStorage.AnojFXEffects,
})
```

### 2. Client: `StarterPlayerScripts/AnojFXClient` (LocalScript)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnojFX = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("AnojFX"))

AnojFX.addAssets(ReplicatedStorage:WaitForChild("AnojFXAssets"))
AnojFX.start({
	effects = ReplicatedStorage:WaitForChild("AnojFXEffects"),
})
```

### 3. Efek: ModuleScript di `AnojFXEffects`

Efek ini tidak butuh template sama sekali, jadi bisa langsung dicoba.

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnojFX = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("AnojFX"))

return AnojFX.effect({
	name = "Slam",
	replicate = true,
	cooldown = 1,
	play = function(fx, params)
		local ground = fx:ground()
		fx:crack(nil, ground, { size = 16 })
		fx:shockwave(ground, { size = 30, count = 2 })
		fx:rocks({ at = ground, count = 12, radius = 7 })
		fx:debris({ at = ground, count = 8 })
		fx:light(ground * CFrame.new(0, 2, 0), { color = Color3.fromRGB(255, 210, 150) })
		fx:shake("slam")
		fx:flash()
	end,
})
```

### 4. Putar dari LocalScript mana pun

```lua
AnojFX.play("Slam")
AnojFX.play("Slam", { at = Vector3.new(0, 5, 0) })
```

Tidak perlu `Destroy`, `Debris`, atau mengembalikan kamera secara manual.

### Type

`AnojFX.effect` memberi type `Context` pada `fx`, jadi editor dengan luau-lsp langsung menyarankan semua method `fx:` beserta opsinya. Type juga bisa dipakai di kode sendiri:

```lua
local AnojFX = require(ReplicatedStorage.Packages.AnojFX)

type Context = AnojFX.Context
type Handle = AnojFX.Handle

local handle: Handle? = AnojFX.play("Slam")
```

Type yang diekspor: `Context`, `Definition`, `Handle`, `StartOptions`, `Params`, `Target`, `MotionHandle`, `ShakeHandle`.

## Pengaturan efek (`AnojFX.effect({...})`)

| Field | Default | Arti |
|---|---|---|
| `name` | nama ModuleScript | nama untuk `AnojFX.play` |
| `play(fx, params)` | wajib | isi efeknya |
| `stop(fx, params)` | – | dipanggil saat efek berakhir, sebelum dibersihkan |
| `finish(fx, params)` | – | dipanggil saat `handle:finish()` atau `AnojFX.unbind`, supaya efek bisa memudar dulu (misalnya `fx:fadeOut`). Efek baru dihentikan setelah semua yang di-`linger` selesai. Tanpa `finish`, efek langsung dihentikan. |
| `finishTime` | `5` | batas aman lamanya `finish` sebelum efek dihentikan paksa |
| `replicate` | `false` | `true` berarti efek juga muncul di layar pemain lain |
| `cooldown` | `0` | jeda minimal (detik) per pemain |
| `limit` | – | jumlah maksimum instance yang jalan bersamaan per pemain; yang paling lama dihentikan |
| `range` | `600` | pemain lain di luar jarak ini tidak merender efek (hemat performa) |
| `maxDuration` | `60` | batas aman; efek dihentikan paksa setelah waktu ini |
| `release` | `0.5` | lama transisi kamera kembali ke posisi normal |
| `camera` | `"owner"` | `"all"` atau `false`: siapa yang kameranya boleh digerakkan |
| `screen` | `"owner"` | `"all"` atau `false`: siapa yang mendapat flash, blur, atau bar |
| `shake` | – | `"all"` agar pemain lain juga ikut terguncang |
| `assets` | – | Folder atau nama folder di `AnojFXAssets` yang dicari lebih dulu |
| `validate(player, params)` | – | **server**: kembalikan `false` untuk menolak permintaan client |
| `server(player, params)` | – | **server**: logika server, misalnya damage atau hitbox |
| `allowCharacter` | `false` | `true` agar client boleh mengirim `params.character` selain karakternya sendiri (misalnya efek di NPC atau target). Tanpa ini, server menolak permintaan seperti itu. |
| `maxDelay` | `1.5` | efek pemain lain yang tiba lebih telat dari ini (detik) dilewati. Isi `math.huge` agar selalu diputar. |

Aset dicari dengan urutan berikut: `assets` milik efek → folder `Assets` di dalam ModuleScript efek → semua folder dari `AnojFX.addAssets`. Path bisa memakai `/`, misalnya `fx:spawn("Meshes/ThinCircleShockwave")`.

## API `fx` (di dalam `play`)

### Data
`fx.player`, `fx.character`, `fx.humanoid`, `fx.root`, `fx.params`, `fx.owner` (true kalau ini pemain lokal), `fx.name`, `fx.latency` (detik keterlambatan paket untuk efek pemain lain, 0 untuk milik sendiri)

### Posisi
| Fungsi | Hasil |
|---|---|
| `fx:origin()` | CFrame dari `params.at`, atau HRP kalau tidak ada |
| `fx:at(offset?)` | origin digeser oleh offset lokal (`Vector3` atau `CFrame`) |
| `fx:ground(pos?)` | CFrame di permukaan tanah, mengikuti kemiringan dan arah hadap karakter |
| `fx:orbit(jarak, tinggi, sudut)` | CFrame kamera yang mengelilingi karakter |

### Objek dan partikel
| Fungsi | Hasil |
|---|---|
| `fx:spawn(nama, posisi?, opsi?)` | clone aset, taruh di posisi, lalu jalankan emitter-nya. Opsi: `follow` (true atau Part untuk di-weld), `scale`, `offset`, `ground`, `lifetime`, `amount` (pengali EmitCount), `play = false`, `parent` |
| `fx:play(obj, pengali?)` | jalankan ulang partikel, beam, dan suara berdasarkan attribute |
| `fx:burst(obj, jumlah?)` | `Emit` langsung |
| `fx:start(obj)` / `fx:stop(obj)` | nyalakan atau matikan emitter (`stop` menunggu partikel habis). `start` mengikuti kait `amount` lewat `Rate`. |
| `fx:fadeOut(obj, waktu?)` | matikan emitter, pudarkan part/beam/light, lalu hapus |
| `fx:remove(obj, setelah?)` | hapus sekarang atau setelah beberapa detik |
| `fx:add(apaSaja)` | daftarkan apa saja (Instance, koneksi, fungsi, thread) supaya ikut dibersihkan |
| `fx:sound(id atau Sound, parent?, props?)` | putar suara, lalu hapus otomatis setelah selesai |
| `fx:animation(id, props?)` | putar animasi di karakter, berhenti otomatis saat efek selesai |
| `fx:timeScale(obj atau nil, nilai, waktu?)` | ubah kecepatan partikel untuk slow-motion (`0.2`) atau fast-forward (`2`). Isi `nil` untuk semua objek hasil `fx:spawn` di efek ini. Kalau `waktu` diisi, perubahannya di-tween. |
| `fx:recolor(obj, Color3 atau ColorSequence)` | ganti warna semua partikel, beam, trail, light, decal, dan part yang terlihat. Cocok untuk varian warna. |
| `fx:light(posisi?, opsi)` | kilatan PointLight. Opsi: `color`, `accent`, `brightness` (5), `range` (16), `fadeIn`, `time`, `fadeOut`, `shadows`. Part-nya dipakai ulang lewat pool. |
| `fx:highlight(target?, opsi)` | Highlight di karakter atau model. Opsi: `color`, `accent`, `outline`, `fill` (0.5), `onTop`, `fadeIn`, `time` (`math.huge` = sampai efek selesai), `fadeOut` |
| `fx:texture(sumber)` | ubah nama texture, angka ID, atau Decal menjadi `rbxassetid://…` |
| `fx:attach(aset, part?, opsi)` | tempel template ke bagian badan atau part lain (default HRP). Isi Folder template diperlakukan satu per satu: Attachment dipindah ke part dengan `offset` dan `direction`, Highlight memakai `Adornee` = model part itu (atau `adornee`) dan memudar selama attribute `FadeTime`, sisanya ditaruh di part. Opsi: `offset` (Vector3/CFrame), `direction` (Vector3 dunia; sumbu -Z Attachment menghadap ke sana), `adornee`, `scale` (ukuran partikel), `amount`, `lifetime` (setelahnya emitter dan trail dimatikan lalu dihapus), `play = false`. Mengembalikan daftar objek yang ditempel. |
| `fx:hitstop(durasi, model?, opsi)` | hentikan sebentar semua animasi yang sedang jalan di model-model itu (default karakter pemilik), lalu lanjutkan. Opsi `speed` (0) untuk melambat, bukan berhenti. Kecepatan hanya dikembalikan kalau belum diubah script lain. Mengembalikan fungsi untuk mengakhirinya lebih cepat. |

### Tanah dan batu
Semua fungsi di bawah ini otomatis menyesuaikan kemiringan tanah, mengabaikan karakter, lalu menghilang sendiri.

| Fungsi | Hasil |
|---|---|
| `fx:crack(texture?, posisi?, opsi)` | retakan datar di tanah. `texture` bisa berupa nama dari `VFXStudio_Assets` (misalnya `"SpiderwebCrack"`), angka ID, atau `nil` untuk default. Opsi: `size` (16), `start` (0.6, ukuran awal sebelum membesar), `grow` (0.12), `time` (3), `fadeIn`, `fadeOut` (1), `color`, `accent`, `rotate` (true), `transparency` |
| `fx:shockwave(posisi?, opsi)` | cincin gelombang yang melebar di tanah. Opsi: `size` (30), `from` (2), `time` (0.5), `count` (jumlah cincin), `gap` (0.08), `texture`, `color`, `accent`, `style` |
| `fx:rocks(opsi)` | cincin batu yang mencuat dari tanah lalu tenggelam lagi. Material dan warnanya diambil dari permukaan di bawahnya (Part atau Terrain), dan air dilewati. Opsi: `at`, `count` (10), `radius` (8), `size` (angka atau `{min, max}`), `tilt` (35°), `layers` (1), `rise` (0.15), `time` (3), `sink` (0.6), `stagger`, `template` (misalnya `"Meshes/RockChunkA"`), `material`, `color`. Batu tanpa `template` dipakai ulang lewat pool. |
| `fx:debris(opsi)` | pecahan batu yang terlempar dengan fisika, lalu mengecil dan hilang. Opsi: `at`, `count` (8), `size` (`{0.4, 1}`), `speed` (`{30, 55}`), `spread` (50°), `direction`, `time` (3), `fade` (0.5), `collide` (true), `material`, `color`. Pecahannya dipakai ulang lewat pool. |

Contoh (Slam lengkap):

```lua
local ground = fx:ground()
fx:spawn("Slam", ground)
fx:crack(nil, ground, { size = 16 })
fx:shockwave(ground, { size = 30, count = 2 })
fx:rocks({ at = ground, count = 12, radius = 7 })
fx:debris({ at = ground, count = 8 })
fx:light(ground * CFrame.new(0, 2, 0), { color = Color3.fromRGB(255, 210, 150) })
```

| `fx:mark(texture?, posisi?, arah?, opsi)` | bekas di permukaan apa saja (dinding, meja, tong). Ray ditembakkan dari `posisi` ke `arah` (default ke bawah) sejauh `depth` (8); kalau kena, decal menempel menghadap permukaan itu. Opsinya sama dengan `fx:crack`. Mengembalikan `nil` kalau tidak kena apa-apa. |

### Waktu
| Fungsi | Hasil |
|---|---|
| `fx:wait(detik atau Tween atau Signal)` | tunggu |
| `fx:tween(obj, waktu, goals, style?, dir?, delay?)` | tween yang ikut dibersihkan otomatis. Selain semua `Enum.EasingStyle`, ada easing tambahan: `"Smooth"`, `"Smoother"`, `"Spring"`, `"SoftSpring"`, `"HardSpring"`, `"Wiggle"`, `"Snap"`, `"Steps"`, dan `"Punch"` (menuju goal lalu kembali ke awal, cocok untuk efek denyut) |
| `fx:delay(detik, fn)` / `fx:run(fn)` | thread aman; error-nya tidak menghentikan game |
| `fx:loop(durasi, fn(alpha, elapsed, dt))` | loop Heartbeat; kembalikan `false` untuk berhenti |
| `fx:every(interval, durasi, fn(i))` | ulangi fungsi setiap interval |
| `fx:linger(detik)` | tahan efek tetap hidup selama sekian detik |
| `fx:finish()` | akhiri efek sekarang juga, tanpa menjalankan `finish` milik efek |

### Gerakan (Motion)
Fungsi-fungsi ini menggantikan script lama seperti SimpleBobbing, Bobbing, RotateScript, Motor6DRotation, Motor6DMovement, Shake, Figure8MoveScript, SOD, HueShift, SillyTimescale, dan ParticleVisualizer. Semuanya berjalan di satu loop bersama. Hasilnya **bisa ditumpuk**, misalnya bob + spin pada objek yang sama. Kalau dihentikan, objek kembali ke posisi atau warna aslinya.

Target bisa berupa Part anchored, Model, Attachment, Bone, Motor6D/Weld, AnimationConstraint, atau Part tidak anchored yang punya Motor6D/Weld (sambungannya yang digerakkan).

| Fungsi | Opsi (default) |
|---|---|
| `fx:bob(obj, opsi)` | `height` (0.5), `speed` (0.5 putaran/detik), `axis` (`"Y"` atau Vector3), `move` (Vector3, menggantikan height+axis), `tilt` (derajat), `sync` |
| `fx:spin(obj, opsi)` | `speed` (90 derajat/detik), `axis` (`"Y"`), `pulseSpeed` (kecepatan kedua, berdenyut halus), `pulseTime` (3) |
| `fx:jitter(obj, opsi)` | `amount` (0.3 stud), `speed` (20), `rotation` (derajat) |
| `fx:path(obj, opsi)` | `shape` (`"Figure8"`, `"Circle"`, `"Line"`, `"Square"`, `"Wave"`), `size` (4), `speed` (0.25), `plane` (`"XY"`, `"XZ"`, `"YZ"`, relatif ke orientasi objek) |
| `fx:spring(obj, target, opsi)` | mengikuti target dengan gerak pegas (Second Order Dynamics). `frequency` (2), `damping` (0.5; di bawah 1 berarti memantul), `response` (1; di bawah 0 berarti antisipasi), `rotate` (true), `offset` |
| `fx:rainbow(obj, opsi)` | warna pelangi untuk part, light, partikel, beam, trail, decal, highlight, dan UI. `time` (4 detik/siklus), `mode` (`"shift"` menggeser hue warna asli, `"solid"` mengganti dengan warna pelangi penuh), `saturation`, `value`, `ignore` (daftar ClassName), `ignoreTag` |
| `fx:audio(obj, sound?, opsi)` | partikel dan light bereaksi terhadap musik. `mode` (`"size"`, `"timescale"`, `"both"`), `strength` (1), `divisor` (400), `min` (0.1), `max` (3), `smooth` (12), `autoplay` |
| `fx:curve(obj, {titik...}, waktu, opsi)` | gerak di kurva Bezier dengan **kecepatan konstan**. Titik bisa Vector3, CFrame, Part, atau Attachment; titik berupa Part ikut bergerak kalau part-nya bergerak. Opsi: `face` (true, menghadap arah gerak), `style`/`direction` (easing), `up`, `offset`, `done` (fungsi) |
| `fx:bubble(posisi?, opsi)` | bola kaca atau energi yang membesar lalu memudar. `size` (20), `from` (1), `time` (0.6), `color`, `accent`, `material` (ForceField), `mesh` (misalnya `"Meshes/HighResSphere"`), `style` |

Semua fungsi Motion mengembalikan handle dengan `:stop()` dan `:set(opsi, nilai)`. Handle ini berhenti otomatis saat efek selesai.

**Tanpa script sama sekali (tag + attribute di Studio).** Beri tag CollectionService pada objek, lalu atur attribute dengan awalan nama tag-nya. Perubahan attribute langsung berlaku saat game berjalan, dan objek yang ter-stream in/out ditangani otomatis.

| Tag | Attribute (contoh) |
|---|---|
| `AnojBob` | `BobHeight`, `BobSpeed`, `BobTilt`, `BobAxis`, `BobMove` |
| `AnojSpin` | `SpinSpeed`, `SpinAxis`, `SpinPulseSpeed`, `SpinPulseTime` |
| `AnojJitter` | `JitterAmount`, `JitterSpeed`, `JitterRotation` |
| `AnojPath` | `PathShape`, `PathSize`, `PathSpeed`, `PathPlane` |
| `AnojRainbow` | `RainbowTime`, `RainbowMode`, `RainbowSaturation`, `RainbowValue` |
| `AnojSpring` | ObjectValue anak bernama `SpringTarget`, lalu `SpringFrequency`, `SpringDamping`, `SpringResponse` |
| `AnojAudio` | ObjectValue `AudioSound` (atau Sound pertama di dalam/di sebelahnya), lalu `AudioMode`, `AudioStrength`, `AudioDivisor`, `AudioAutoplay` |

Objek yang jauh dari kamera (`AnojFX.Motion.range`, default 400 stud) tidak di-update supaya hemat performa.

### Kamera (hanya pemilik, kecuali `camera = "all"`)
| Fungsi | Hasil |
|---|---|
| `fx:shake(preset atau power, durasi?, roughness?)` | guncangan sekali. Preset: `bump`, `hit`, `explosion`, `slam`, `earthquake`, `vibration`, `rumble`, `handheld`. Dengan preset, argumen kedua menjadi pengali kekuatan. |
| `fx:rumble(preset atau power)` | guncangan terus-menerus; panggil `:stop(fade?)`. Berhenti otomatis saat efek selesai. |
| `fx:camera(cframe, waktu?, style?, dir?)` | pindahkan kamera (otomatis Scriptable) |
| `fx:lookAt(target, dari?, waktu?)` | arahkan kamera ke target |
| `fx:follow(fn(dt) -> CFrame)` | kamera mengikuti fungsi setiap frame |
| `fx:fov(nilai, waktu?)` | ubah FieldOfView |
| `fx:releaseCamera(waktu?)` | kembalikan kamera sekarang. Kalau tidak dipanggil, kamera kembali otomatis di akhir efek. |

Selama kamera dikunci (`AnojFX.lockCamera`), `fx:camera`, `fx:lookAt`, `fx:follow`, dan `fx:fov` tidak melakukan apa-apa. Shake tetap jalan. Shake bisa dimatikan per efek dengan `shake = false`.

### Layar (hanya pemilik, kecuali `screen = "all"`)
`fx:flash(opsi)`, `fx:tint(color, opsi)`, `fx:blur(size, opsi)`, `fx:impact(targets?, opsi)` (impact frame hitam-putih), `fx:bars(opsi)` (letterbox sinematik, panggil `:hide()`), `fx:vignette(color, opsi)`.
Opsi yang umum dipakai: `fadeIn`, `time`, `fadeOut`.

## API `AnojFX`

| Fungsi | Hasil |
|---|---|
| `AnojFX.start({ effects, assets, ...kait })` | wajib dipanggil sekali di server **dan** di client. Kait dijelaskan di bagian [Kait untuk game](#kait-untuk-game) |
| `AnojFX.hooks({ ...kait })` | pasang, ganti, atau lepas kait setelah `start`. Juga menerima `maxDelay`, `maxActive`, dan `poolSize`. |
| `AnojFX.bind(model, nama, nilai?)` / `AnojFX.unbind(model, nama)` | efek menetap, misalnya aura. Disimpan sebagai attribute `AnojFX_<nama>` dan tag `AnojFXBound`, jadi pemain yang masuk belakangan atau yang baru menerima stream model itu tetap melihatnya. Panggil di server agar semua pemain melihat, atau di client untuk diri sendiri. Efek berjalan sampai di-`unbind` (lewat `finish` efek, jadi bisa memudar), nilainya berubah (efek diulang dengan `params.value` baru), atau modelnya keluar dari game. Efek menetap tidak dihitung di `maxActive` dan tidak dibatasi `maxDuration`. |
| `AnojFX.bound(model)` | nama efek menetap yang sedang jalan di model itu (client) |
| `AnojFX.lockCamera(alasan)` | kunci kamera untuk cutscene atau UI milik game. Efek yang sedang memegang kamera langsung melepasnya. Mengembalikan fungsi untuk membuka kunci; kunci baru lepas setelah semua alasan dibuka. |
| `AnojFX.play(nama, params?)` | **client**: putar efek dan replikasi kalau `replicate`, lalu kembalikan `Handle`. **server**: kirim ke semua client (`params.player` = pemilik, `params.targets` = daftar pemain tertentu) |
| `AnojFX.preview(nama, params?)` | putar efek lokal tanpa cooldown dan tanpa replikasi (untuk testing) |
| `AnojFX.stop(nama?, player?)` | hentikan efek yang sedang jalan |
| `AnojFX.addEffects(folder)` / `AnojFX.addEffect(def)` | daftarkan efek |
| `AnojFX.addAssets(folder)` | tambah folder pencarian aset |
| `AnojFX.preload(nama?)` | preload aset efek |
| `AnojFX.setEnabled(bool)` / `AnojFX.setShake(bool)` | setting pemain: matikan VFX pemain lain atau matikan screen shake |
| `AnojFX.list()`, `AnojFX.get(nama)`, `AnojFX.playing(nama?)` | informasi efek |
| `AnojFX.Played` | Signal yang terpicu setiap kali efek diputar |
| `AnojFX.tween(obj, waktu, goals, style?, dir?, delay?)` | tween dengan easing tambahan di luar efek |
| `AnojFX.Motion.bob/spin/jitter/path/spring/rainbow/audio(...)` | Motion di luar efek, misalnya untuk dekorasi map. Simpan handle-nya, lalu panggil `:stop()` saat tidak dipakai. |
| `AnojFX.Curve.new({titik...})` | kurva: `:position(alpha)`, `:cframe(alpha)`, `.length` |
| `AnojFX.start({ motion = false })` | matikan sistem tag Motion kalau tidak dipakai |
| `AnojFX.start({ maxActive = 64 })` | jumlah efek maksimum yang jalan bersamaan di satu client. Kalau penuh, efek pemain lain dilewati, dan efek milik sendiri menghentikan efek pemain lain yang paling lama. `0` berarti tanpa batas. |
| `AnojFX.start({ poolSize = 64 })` | jumlah part cadangan per jenis (`Light`, `Rock`, `Debris`) yang disimpan untuk dipakai ulang. `0` mematikan pool. `AnojFX.Pool.clear()` mengosongkannya. |
| `AnojFX.version` | versi paket |

**Handle** (hasil `AnojFX.play`): `handle:stop()`, `handle:finish()` (akhiri lewat `finish` milik efek), `handle:wait()`, `handle:isPlaying()`, `handle.Finished:Connect(fn)`.

## Attribute di aset (diatur di Studio)

| Attribute | Pada | Arti |
|---|---|---|
| `EmitCount` | ParticleEmitter | jumlah partikel yang di-`Emit` |
| `EmitDelay` | Particle, Beam, Sound, Light | jeda sebelum mulai |
| `EmitDuration` | Particle, Beam, Light | lama menyala (`Enabled`) |

Emitter yang `Enabled = true` tanpa attribute dianggap kontinu, misalnya aura. Emitter seperti ini menyala terus sampai `fx:stop` atau `fx:fadeOut` dipanggil, atau sampai efek selesai.

Efek berakhir otomatis setelah fungsi `play` selesai **dan** semua partikel, tween, atau suara yang dibuat lewat `fx` sudah habis.

## Kait untuk game

Kait menyambungkan AnojFX ke setting game kamu. Semuanya opsional dan hanya berlaku di client. Pasang lewat `AnojFX.start` atau `AnojFX.hooks`. Isi `false` untuk melepas kait.

```lua
AnojFX.start({
	effects = ReplicatedStorage:WaitForChild("AnojFXEffects"),
	color = function(player, params, name)
		return accentOf(player)
	end,
	shake = function()
		return settings.screenShake
	end,
	amount = function()
		return if settings.fewerParticles then 0.5 else 1
	end,
	visible = function(player, params, name, owner)
		return owner or not menuCovers()
	end,
	soundGroup = function(sound, name)
		return SoundService.SFX
	end,
	camera = function(player, params, name, owner)
		return not inCutscene()
	end,
})
```

| Kait | Kembalian | Arti |
|---|---|---|
| `color(player, params, name)` | `Color3` / `ColorSequence` / `nil` | warna aksen pemilik efek. Objek dengan attribute `Accent = true` (beserta isinya) otomatis diwarnai saat lewat `fx:spawn`, `fx:play`, atau `fx:start`. Opsi `accent = true` memakai warna ini di `fx:light`, `fx:highlight`, `fx:crack`, `fx:shockwave`, dan `fx:bubble`. `color` yang diisi langsung tetap menang. Juga bisa dibaca lewat `fx:accent()`. |
| `shake()` | `boolean` atau angka 0–1 | `false` mematikan shake, angka menjadi skala kekuatan. Attribute `AnojFXNoShake` (`AnojFX.setShake`) tetap berlaku. |
| `amount()` | angka ≥ 0 | pengali global partikel. `EmitCount` dikalikan dengan nilai ini dan dengan `amount` per pemanggilan. `Rate` emitter kontinu dan emitter `EmitDuration` juga dikalikan; `Rate` aslinya disimpan di attribute `AnojFXBaseRate`. `0` berarti tidak ada partikel sama sekali. |
| `visible(player, params, name, owner)` | `boolean` | `false` berarti efek tidak diputar di layar ini. `owner` bernilai `true` untuk efek milik pemain lokal, jadi game bisa memilih tetap memutar efek sendiri. |
| `soundGroup(sound, name)` | `SoundGroup` / `nil` | SoundGroup untuk `fx:sound` dan suara di dalam template yang belum punya SoundGroup |
| `camera(player, params, name, owner)` | `boolean` | `false` berarti efek ini tidak boleh menggerakkan kamera. Untuk mengunci semua efek sekaligus, pakai `AnojFX.lockCamera`. |
| `sound(nama, parent, efek, props)` | apa saja | dipanggil saat `fx:sound` menerima nama (teks tanpa `://`). Cocok untuk game yang menyimpan asset ID di satu tempat atau memakai Audio API. Nilai kembaliannya diteruskan sebagai hasil `fx:sound`. `parent` adalah HRP pemilik, atau part sementara di posisi efek. |
| `animation(nama, efek)` | `Animation`, ID, atau `{ id, priority?, looped? }` | dipanggil saat `fx:animation` menerima nama. `priority` dan `looped` dipakai kalau tidak diisi saat memanggil. |

Warna aksen juga bisa diatur per pemanggilan lewat `params.color`, yang menang atas kait `color`. Berguna untuk efek NPC yang tidak punya pemain.

Untuk guncangan di luar efek, panggil `AnojFX.Camera.shake(preset atau power, ...)`. Dengan begitu game cukup memakai satu sistem shake, dan kait `shake` berlaku juga di sana.

## Multiplayer dan keamanan

- `replicate = true`: client yang memutar efek mengirim permintaan ke server, lalu server meneruskannya ke pemain lain. Pemain yang memutar langsung melihat efeknya tanpa delay jaringan.
- Server memeriksa setiap permintaan: efek harus terdaftar dan `replicate = true`, ada rate limit (20 burst, 10/detik per pemain), cooldown, sanitasi parameter (tanpa NaN, maksimal 32 key, kedalaman 3), lalu `validate`.
- `params.character` harus karakter milik pengirim. Selain itu permintaan ditolak, kecuali efeknya memakai `allowCharacter = true`. Instance lain di `params` tidak bisa dicek otomatis; periksa sendiri di `validate`.
- Setiap paket diberi cap waktu `params.sent` (waktu server). Di layar pemain lain, efek yang tiba lebih telat dari `maxDelay` dilewati, dan lama keterlambatannya tersedia di `fx.latency` supaya efek bisa memajukan waktunya sendiri. Key `sent` dipakai AnojFX, jadi jangan dipakai untuk parameter lain.
- Server hanya mengirim efek ke pemain yang karakternya berada dalam `range` efek ditambah 100 stud (`AnojFX.Net.rangeMargin`) dari posisi efek. Pemilik efek dan pemain tanpa karakter selalu dikirimi. Daftar `params.targets` dari server tidak disaring.
- Paket yang membawa `params.character` diberi tanda `params.hasCharacter`. Kalau karakter itu belum ter-stream di client penerima (StreamingEnabled), efeknya dilewati, bukannya diputar di tempat yang salah. Efek pemain lain yang tidak punya posisi sama sekali juga dilewati. Key `hasCharacter` dipakai AnojFX.
- Untuk damage atau hitbox, gunakan `server = function(player, params) ... end` atau logika server milikmu sendiri. Jangan percaya angka yang dikirim client.
- Pemain bisa mematikan VFX pemain lain lewat `AnojFX.setEnabled(false)` dan mematikan shake lewat `AnojFX.setShake(false)`.


## Batas dan performa

- `maxActive` (default 64) membatasi jumlah efek yang jalan bersamaan di satu client. Efek milik pemain lokal selalu diputar.
- `limit` per efek menghentikan salinan paling lama dari efek yang sama milik pemain yang sama.
- `range` (default 600) melewati efek pemain lain yang terlalu jauh dari kamera.
- Part dari `fx:light`, `fx:rocks` (tanpa `template`), dan `fx:debris` disimpan di pool dan dipakai ulang, sehingga tawuran ramai tidak terus membuat dan menghapus part.
- Efek pemain lain diputar dengan detail lebih rendah semakin jauh dari kamera: penuh sampai `AnojFX.Runner.detailNear` (60 stud), lalu turun sampai `detailMin` (0,25) di ujung `range`. Nilainya ada di `fx.detail` dan otomatis mengalikan partikel di `fx:spawn`, `fx:attach`, `fx:play`, dan `fx:burst`. Matikan per efek dengan `detail = false`.

## Tes

Tes unit ada di folder `tests` dan tidak ikut paket Wally. Modul `*.spec` jalan di server, `*.client.spec` di client. Cara menjalankannya:

1. `rojo serve test.project.json`, lalu sambungkan plugin Rojo di place kosong yang punya karakter (tes client butuh karakter dan Animator).
2. Tekan Play, lalu jalankan di command bar server dan di command bar client:

```lua
require(game.ReplicatedStorage.AnojFXTests.RunTests)(game.ReplicatedStorage.AnojFX)
```

Hasilnya muncul di Output: `[AnojFX tests, server] N run, N passed, 0 failed` dan baris yang sama untuk client.

## CI

Setiap push ke `main` dan setiap pull request menjalankan `luau-lsp analyze` pada `src` dan `tests` lewat GitHub Actions (`.github/workflows/ci.yml`). Tes unit butuh Roblox, jadi tetap dijalankan di Studio.
