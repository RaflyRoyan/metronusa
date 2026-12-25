# Metronusa Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Game strategi Android tentang mengatur trayek angkot, bus, dan kereta sampai 60% warga naik angkutan umum.

**Architecture:** Simulasi murni di `sim/` mengubah satu objek `GameState` tanpa menyentuh node atau layar. Tampilan di `ui/` membaca state itu dan mengirim perintah lewat `sim/lines.gd`. Satu hari terdiri dari 4 langkah: pagi sibuk, siang, sore sibuk, malam.

**Tech Stack:** Godot 4.8, GDScript, GL Compatibility, penguji sendiri di `tests/run.sh`.

**Spec:** `docs/superpowers/specs/2026-12-25-metronusa-design.md`

## Global Constraints

- Android dengan layar horizontal, kanvas dasar 1280x720, tanpa internet dan tanpa plugin.
- `sim/` tidak boleh memakai Node, `randi()`, `randf()`, atau `Time`.
- Seed dan perintah yang sama harus menghasilkan state yang sama.
- Peta 32x32 petak. Petak = `y * 32 + x`. Satu tahun = 12 bulan x 30 hari. Batas permainan 10 tahun = 3600 hari.
- Semua teks yang dilihat pemain berbahasa Indonesia. Uang disimpan sebagai `int` rupiah.
- Semua angka keseimbangan ada di `sim/balance.gd`.
- Tombol minimal 48 dp (96 satuan kanvas) dan berada di dalam area aman layar.
- Semua variabel, parameter, dan nilai kembali diberi tipe.
- Tes: `bash tests/run.sh`, atau `bash tests/run.sh test_x.gd` untuk satu berkas. Harapan lulus: `N passed, 0 failed`.
- Pesan commit diakhiri `Co-Authored-By: WOZCODE <contact@withwoz.com>`.

## Review Focus

1. Trayek dihapus atau diubah saat permainan berjalan: tidak ada rujukan ke trayek lama (Task 3).
2. Banjir memutus satu-satunya jalan: warga batal bepergian, tanpa `NAN` atau crash (Task 6).
3. Trayek dengan armada 0: tidak melayani siapa pun, tanpa pembagian dengan nol (Task 4).
4. Simpanan rusak atau dari versi lain: game menawarkan permainan baru, bukan layar kosong (Task 7).
5. Telepon masuk atau aplikasi ditinggalkan: permainan tersimpan, berhenti, dan tidak melompat saat dibuka lagi (Task 8).

## Struktur File

| File | Tanggung jawab |
|---|---|
| `sim/balance.gd` | Angka keseimbangan |
| `sim/game_state.gd` | Data permainan dan tipe |
| `sim/rng.gd`, `sim/city.gd` | Pengacak ber-seed, peta awal, pertumbuhan |
| `sim/roads.gd` | Kecepatan jalan dan rute motor |
| `sim/lines.gd` | Perintah pemain untuk trayek |
| `sim/transit.gd` | Rute angkutan umum termasuk transit |
| `sim/demand.gd` | Pilihan warga dan beban jalan |
| `sim/events.gd` | Empat kejadian |
| `sim/game.gd` | Permainan baru, langkah waktu, kas, menang/kalah |
| `sim/save_store.gd` | Simpan dan muat |
| `ui/*.gd` | Peta, sentuhan, panel, loop |

Berkas `sim/` selain `game_state.gd` berisi fungsi `static` dengan `class_name` sesuai nama di Interfaces.

---

### Task 1: Data permainan dan kota

**Files:** Create `sim/balance.gd`, `sim/game_state.gd`, `sim/rng.gd`, `sim/city.gd`. Test `tests/test_city.gd`. Delete `tests/test_setup.gd` hanya jika kedua tesnya dipindah ke `tests/test_main.gd`.

**Interfaces:**
- Produces: kelas di bawah, `Rng.next(s: GameState) -> float` dalam rentang [0,1), `CityMap.create(s: GameState) -> void`, `CityMap.grow(s: GameState) -> void`, `CityMap.road_next_to(s: GameState, tile: int) -> int` (jalan terbuka di sebelah petak zona, `-1` jika semua tertutup banjir).

```gdscript
class_name GameState extends RefCounted
enum Mode { ANGKOT, BUS, KERETA }
enum ZoneKind { RUMAH, KANTOR, PASAR, SEKOLAH }
enum Result { MAIN, MENANG, KAS_HABIS, MACET_TOTAL, WAKTU_HABIS }
enum EventKind { BANJIR, KONSER, MUDIK, DEMO }

class Zone: # id: int, tile: int, kind: ZoneKind, size: float
class Line: # id: int, mode: Mode, stops: PackedInt32Array, path: PackedInt32Array,
            # fleet: int, fare: int, opened_day: int, riders: int, income: int, cost: int
class Group: # from: int, to: int, trips: float, share: float, motor_cost: float,
             # transit_cost: float, lines: PackedInt32Array, motor_path: PackedInt32Array
class Event: # kind: EventKind, start_day: int, end_day: int, tiles: PackedInt32Array, zone: int

var rng: int; var day: int; var period: int; var cash: int
var road: PackedByteArray; var low: PackedByteArray; var bus_lane: PackedByteArray
var zones: Array[Zone]; var lines: Array[Line]; var next_line_id: int
var groups: Array[Group]; var road_load: PackedFloat64Array; var events: Array[Event]
var share_history: PackedFloat64Array # maksimal 30 hari
var avg_speed: float; var negative_days: int; var jam_days: int; var result: Result
```

Biaya yang tidak tersedia bernilai `-1.0`. Zona yang tidak ada bernilai `-1`.

- [x] **Step 1:** Penyiapan proyek Godot di `D:\code\metronusa` selesai: layar horizontal, penguji, dan ekspor Android.
- [ ] **Step 2:** Tulis tes yang gagal:
  - `test_kota_valid`: `road.size() == 1024`, keempat jenis zona ada, jumlah zona 18 sampai 28, setiap zona bersebelahan dengan jalan, semua jalan tersambung, dan ada jalan di dataran rendah.
  - `test_acak_bisa_diulang`: dua state dengan `rng` 7 menghasilkan 5 nilai yang sama.
  - `test_kota_tumbuh`: `grow` menaikkan total `size`.
- [ ] **Step 3:** Jalankan `bash tests/run.sh test_city.gd`. Harapan: gagal.
- [ ] **Step 4:** Implementasikan. `Rng` memakai mulberry32 dengan state 32-bit supaya aman di JSON. `create` selalu menghasilkan peta yang sama: jalan berbentuk kisi tidak teratur, kantor dan pasar di tengah, rumah di pinggir, dataran rendah di sepanjang sungai.
- [ ] **Step 5:** Jalankan tes lagi. Harapan: lulus. Commit `feat: proyek dan kota awal`.

### Task 2: Jalan dan kemacetan

**Files:** Create `sim/roads.gd`. Test `tests/test_roads.gd`.

**Interfaces (class_name `Roads`):**
- `tile_minutes(s: GameState, tile: int, mode: int) -> float` (`Roads.MOTOR = -1` atau `GameState.Mode`)
- `build(s: GameState) -> AStar2D` (jaringan jalan motor saat ini)
- `path(net: AStar2D, from: int, to: int) -> PackedInt32Array` (antar petak jalan, kosong jika tidak terjangkau)
- `average_speed(s: GameState) -> float` (0 sampai 1, tertimbang beban, 1 jika tanpa beban)
- `is_closed(s: GameState, tile: int) -> bool` (ada di kejadian `BANJIR` yang aktif)

- [ ] **Step 1:** Tulis tes yang gagal:
  - `test_jalan_penuh_lebih_lambat`: menit pada beban 2x kapasitas lebih besar daripada beban 0.
  - `test_jalur_khusus`: pada beban tinggi, bus di jalur khusus secepat jalan kosong, dan motor lebih lambat daripada tanpa jalur khusus.
  - `test_kereta_bebas_macet`: menit kereta sama pada beban 0 dan 3x kapasitas.
  - `test_banjir_memutar_rute`: rute menghindari petak tertutup, dan kosong jika tidak ada jalan lain.
- [ ] **Step 2:** Jalankan tes. Harapan: gagal.
- [ ] **Step 3:** Implementasikan. `menit = dasar * (1 + 0.15 * (beban / kapasitas) ** 4)`, maksimal 20x dasar. Jalur khusus mengalikan kapasitas motor dan angkot dengan 0,6. Rute memakai `AStar2D` bawaan dengan `weight_scale` = menit petak dan dasar motor 1,0, karena pencarian di GDScript terlalu lambat untuk HP.
- [ ] **Step 4:** Jalankan tes. Harapan: lulus. Commit `feat: jalan dan kemacetan`.

### Task 3: Permainan baru dan perintah trayek

**Files:** Create `sim/game.gd`, `sim/lines.gd`. Test `tests/test_lines.gd`.

**Interfaces:**
- `Game.create(game_seed: int) -> GameState`
- Class `Lines`, semua perintah mengembalikan `String` kosong jika berhasil atau alasan penolakan:
  `open(s, mode: int, stops: PackedInt32Array)`, `set_stops(s, id: int, stops: PackedInt32Array)`, `set_fleet(s, id: int, n: int)`, `set_fare(s, id: int, rupiah: int)`, `remove(s, id: int)`, `set_bus_lane(s, tiles: PackedInt32Array, on: bool)`
- `Lines.quote(s, mode: int, stops: PackedInt32Array) -> int`
- `Lines.find(s, id: int) -> GameState.Line` (`null` jika tidak ada)

- [ ] **Step 1:** Tulis tes yang gagal:
  - `test_buka_trayek`: kas berkurang tepat sebesar `quote`, armada awal 1, dan `path` memuat semua halte.
  - `test_halte_tidak_valid`: kurang dari 2 halte, dua halte berurutan yang sama, atau halte angkot/bus di luar jalan ditolak tanpa mengubah state.
  - `test_kas_kurang`: alasannya `"Kas tidak cukup"`.
  - `test_rel_sendiri`: `path` kereta boleh melewati petak bukan jalan, dan biayanya sebanding dengan panjang rel.
  - `test_batas`: armada di luar 0 sampai 50 dan tarif di luar 0 sampai 50000 ditolak.
  - `test_hapus_membersihkan_rujukan`: `Group.lines` yang memuat id itu dikosongkan dan `transit_cost` menjadi `-1.0`. Berlaku juga untuk `set_stops`.
- [ ] **Step 2:** Jalankan tes. Harapan: gagal.
- [ ] **Step 3:** Implementasikan. Rel antarhalte bergerak mendatar lalu tegak. Menambah armada dikenai harga kendaraan, dan mengurangi armada mengembalikan 50%. `set_stops` mengenakan hanya selisih positif `quote`.
- [ ] **Step 4:** Jalankan tes. Harapan: lulus. Commit `feat: perintah trayek`.

### Task 4: Rute angkutan umum

**Files:** Create `sim/transit.gd`. Test `tests/test_transit.gd`.

**Interfaces (class_name `Transit`):**
- `headway(s: GameState, line: GameState.Line) -> float` (menit, `INF` jika tidak beroperasi)
- `is_running(s: GameState, line: GameState.Line) -> bool`
- `class Trip: cost, walk, wait, ride: float; transfers, fare: int; lines, board, alight: PackedInt32Array`
- `class Network` dengan `Transit.build(s: GameState) -> Network` dan `Network.find(from: int, to: int) -> Trip` (`null` jika tidak ada rute)

- [ ] **Step 1:** Tulis tes yang gagal:
  - `test_rute_langsung`: `cost == walk + wait + ride + 8 * transfers + fare / 500.0`, dan `wait` adalah setengah `headway`.
  - `test_transit`: dua trayek bersilangan menghasilkan `transfers == 1` dan dua `lines`.
  - `test_halte_terlalu_jauh`: halte lebih dari 4 petak dari zona menghasilkan `null`.
  - `test_armada_nol`: `headway` bernilai `INF`, tidak beroperasi, dan rutenya `null`.
  - `test_terputus_banjir`: bus yang melewati petak tertutup berhenti, kereta tetap beroperasi.
  - `test_armada_menurunkan_biaya`: armada lebih banyak menurunkan `cost`.
- [ ] **Step 2:** Jalankan tes. Harapan: gagal.
- [ ] **Step 3:** Implementasikan. Kendaraan bolak-balik, jadi `headway = 2 * waktu trayek / armada`. Cari rute dengan Dijkstra pada simpul (trayek, halte), maksimal 2 kali transit. Transit boleh berjalan kaki sampai 2 petak.
- [ ] **Step 4:** Jalankan tes. Harapan: lulus. Commit `feat: rute angkutan umum`.

### Task 5: Pilihan warga, kas, dan menang/kalah

**Files:** Create `sim/demand.gd`. Modify `sim/game.gd`. Test `tests/test_demand.gd`, `tests/test_game.gd`.

**Interfaces:**
- `Demand.build_groups(s: GameState) -> void` (maksimal 120 kelompok)
- `Demand.assign(s: GameState) -> void` (memperbarui `groups`, `road_load`, `avg_speed`, `riders`, dan `income`)
- `Demand.share(s: GameState) -> float` (rata-rata `share_history`)
- `Demand.explain(s: GameState, g: GameState.Group) -> String`
- `Game.step(s: GameState) -> void` (satu periode, diam jika `result != MAIN`)

- [ ] **Step 1:** Tulis tes yang gagal:
  - `test_layanan_bagus_menarik`: setelah 40 langkah, `share` kelompok dengan armada 10 lebih besar daripada armada 1.
  - `test_tarif_mahal_mengusir`: tarif 50000 menurunkan `share`.
  - `test_muatan_terbatas`: `riders` tidak melebihi kapasitas, dan sisanya naik motor.
  - `test_motor_menambah_beban`: beban total tanpa trayek lebih besar daripada dengan trayek ramai.
  - `test_jam_sibuk`: beban periode 0 dan 2 lebih besar daripada 1 dan 3.
  - `test_penjelasan`: teks menyebut menit motor, menit angkutan umum, dan pilihan mayoritas. Tanpa rute, teks memuat `"tidak ada trayek"`.
  - `test_menang`: 30 nilai dengan rata-rata 0,60 menghasilkan `MENANG`, sedangkan 0,59 tidak.
  - `test_kas_habis`: 29 hari negatif masih `MAIN`, hari ke-30 `KAS_HABIS`. Satu hari positif mengembalikan hitungan ke 0.
  - `test_macet_total`: `avg_speed` di bawah 0,15 selama 30 hari berturut-turut menghasilkan `MACET_TOTAL`.
  - `test_waktu_habis`: hari ke-3600 tanpa kemenangan menghasilkan `WAKTU_HABIS`.
  - `test_bisa_diulang`: dua permainan dengan seed dan perintah yang sama identik setelah 400 langkah.
- [ ] **Step 2:** Jalankan tes. Harapan: gagal.
- [ ] **Step 3:** Implementasikan. Target `share` = `1 / (1 + exp((transit_cost - motor_cost) / 8))`, dan `share` bergerak 20% menuju target tiap langkah. Rute tiap kelompok diperbarui bergiliran, seperempat kelompok per langkah, supaya ringan di HP. Biaya motor = menit tempuh + (bensin + parkir) / 500. Kas, `share_history`, dan syarat menang/kalah diproses di akhir hari. Subsidi dan pertumbuhan kota diproses tiap 30 hari.
- [ ] **Step 4:** Jalankan tes. Harapan: lulus. Commit `feat: simulasi warga dan akhir permainan`.

### Task 6: Kejadian

**Files:** Create `sim/events.gd`. Modify `sim/game.gd`, `sim/lines.gd`, `sim/transit.gd`, `sim/demand.gd`. Test `tests/test_events.gd`.

**Interfaces (class_name `Events`):** `roll(s: GameState) -> void` (tiap awal hari), `start(s: GameState, kind: int, zone: int = -1) -> void`, `trip_factor(s: GameState, g: GameState.Group) -> float`, `triggers_demo(s: GameState, mode: int, stops: PackedInt32Array) -> bool`.

- [ ] **Step 1:** Tulis tes yang gagal:
  - `test_banjir`: hanya terjadi pada bulan 11, 12, 1, dan 2, menutup jalan rendah selama 3 hari, lalu terbuka lagi.
  - `test_kota_terputus`: menutup semua jalan di sekitar satu zona lalu menjalankan 40 langkah tidak menghasilkan `NAN` di `road_load` atau `avg_speed`. Kelompok yang terputus punya `motor_cost == -1.0`.
  - `test_konser`: perjalanan ke zona tujuan menjadi 4x selama 1 hari.
  - `test_mudik`: pada bulan 4 tiap tahun selama 7 hari. Perjalanan ke kantor dan sekolah menjadi 0,3x, ke pasar 2x.
  - `test_demo`: menghapus angkot, atau membuka bus/kereta yang melayani 50% atau lebih halte sebuah angkot, menghentikan semua angkot selama 3 hari. Di bawah 50% tidak memicu demo.
- [ ] **Step 2:** Jalankan tes. Harapan: gagal.
- [ ] **Step 3:** Implementasikan. Halte angkot dianggap terlayani jika ada halte baru dalam jarak 2 petak.
- [ ] **Step 4:** Jalankan tes. Harapan: lulus. Commit `feat: kejadian kota`.

### Task 7: Simpan dan muat

**Files:** Create `sim/save_store.gd`. Test `tests/test_save_store.gd`.

**Interfaces (class_name `SaveStore`):** `to_text(s: GameState) -> String`, `from_text(text: String) -> GameState` (`null` jika tidak sah), `save(s: GameState, path: String = "user://metronusa.json") -> bool`, `load_game(path: String = "user://metronusa.json") -> GameState`.

- [ ] **Step 1:** Tulis tes yang gagal:
  - `test_lanjut_sama_persis`: simpan pada langkah 100, muat, lalu jalankan 100 langkah. `to_text` sama dengan permainan yang tidak disimpan.
  - `test_simpanan_rusak`: `""`, `"{"`, `"null"`, `version` 2, dan data tanpa `road` menghasilkan `null` tanpa error di log.
  - `test_cadangan`: jika berkas utama rusak, `load_game` memakai `<path>.bak`.
- [ ] **Step 2:** Jalankan tes. Harapan: gagal.
- [ ] **Step 3:** Implementasikan dengan `JSON.stringify(data, "", true, true)` dan `JSON.new().parse()`. Simpan memakai berkas sementara lalu ganti nama, dan simpanan sebelumnya menjadi `.bak`.
- [ ] **Step 4:** Jalankan tes. Harapan: lulus. Commit `feat: simpan dan muat`.

### Task 8: Tampilan yang bisa dimainkan

**Wajib:** panggil skill `ui-ux-pro-max:ui-ux-pro-max` sebelum menulis kode tampilan, atas permintaan pengguna. Catat keputusan warna, huruf, dan interaksi yang diambil darinya di laporan. Tampilan harus bagus dan nyaman dimainkan, bukan sekadar berfungsi.

**Files:** Create `ui/main.gd`, `ui/clock.gd`, `ui/map_view.gd`, `ui/map_touch.gd`, `ui/line_tool.gd`, `ui/top_bar.gd`, `ui/tool_bar.gd`, `ui/line_panel.gd`, `ui/dialogs.gd`, `ui/theme.gd`. Modify `ui/main.tscn`. Test `tests/test_clock.gd`, `tests/test_line_tool.gd`, `tests/test_main.gd`.

**Interfaces:**
- `CityMap.road_next_to(s: GameState, tile: int) -> int` dari Task 1.
- `Clock.advance(delta: float, speed: int) -> int` (jumlah langkah, sisa waktu disimpan di objek)
- `LineTool`: `mode: int`, `stops: PackedInt32Array`, `tap(s: GameState, tile: int) -> bool`, `undo() -> void`, `cancel() -> void`, `confirm(s: GameState) -> String`

- [ ] **Step 1:** Tulis tes yang gagal:
  - `test_clock`: dalam 1 detik, kecepatan 1 menghasilkan 4 langkah, kecepatan 4 menghasilkan 16, dan jeda 0. `delta` 3600 menghasilkan maksimal 8 langkah tanpa sisa.
  - `test_ketukan_menempel`: ketukan 2 petak dari jalan menempel ke jalan, ketukan 3 petak ditolak.
  - `test_urungkan`: `undo` menghapus halte terakhir, dan aman saat kosong.
  - `test_tinggalkan_aplikasi`: `NOTIFICATION_APPLICATION_PAUSED` menyimpan permainan dan mengatur kecepatan ke 0.
  - `test_simpanan_rusak`: layar awal hanya menawarkan `Permainan baru`.
  - `test_ukuran_tombol`: pada 1280x720 dan 1600x720, semua tombol yang terlihat minimal 96x96 satuan kanvas (48 dp pada HP setinggi 360 dp) dan berada di dalam layar.
- [ ] **Step 2:** Jalankan tes (harapan: gagal), implementasikan `clock.gd` dan `line_tool.gd`.
- [ ] **Step 3:** Buat peta: geser satu jari, zoom dua jari, warna berbeda untuk tiap zona dan trayek, dan kendaraan hiasan di sepanjang `path`. Lapisan: `Kemacetan`, `Permintaan`, `Kepadatan halte`. Gambar ulang jalan dan zona hanya saat berubah.
- [ ] **Step 4:** Buat bilah atas, alat kiri, dan panel kanan sesuai sketsa di spec. Saat menggambar trayek, tampilkan biaya `quote` serta tombol `Buka trayek`, `Urungkan`, dan `Batal`. Alasan penolakan tampil sebagai pesan singkat. Panel trayek memuat armada, tarif, penumpang, untung/rugi, `Ubah halte`, dan `Hapus trayek`.
- [ ] **Step 5:** Ketuk zona untuk menampilkan `Demand.explain` kelompok terbesarnya. Kejadian aktif dan hitungan mundur kekalahan selalu terlihat. Layar awal menawarkan `Lanjutkan` dan `Permainan baru`. Layar akhir menyebut penyebabnya. Tombol kembali Android membatalkan alat, menutup panel, lalu membuka menu jeda.
- [ ] **Step 6:** Simpan otomatis tiap 30 hari permainan, setelah perintah trayek, dan saat aplikasi ditinggalkan.
- [ ] **Step 7:** Jalankan `bash tests/run.sh` (harapan: lulus). Ambil tangkapan layar 1280x720 dan 1600x720, lalu periksa tidak ada teks terpotong. Commit `feat: tampilan permainan`.

### Task 9: Keseimbangan dan APK

**Files:** Modify `sim/balance.gd`. Create `tests/players.gd`, `README.md`. Test `tests/test_balance.gd`.

- [ ] **Step 1:** Tulis tes dengan pemain otomatis yang hanya memakai `Lines`, untuk seed 1, 2, dan 3. Penguji memberi tiap tes di berkas ini proses sendiri.
  - `test_diam_saja`: tidak pernah `MENANG`, dan `avg_speed` tahun ke-5 lebih rendah daripada tahun ke-1 selama permainan masih berjalan.
  - `test_hanya_kereta`, `test_hanya_bus`, `test_hanya_angkot`: tidak pernah `MENANG`.
  - `test_campuran`: angkot pengumpan, bus di jalur khusus, dan kereta di koridor teramai menghasilkan `MENANG`.
  - `test_performa`: rata-rata `Game.step` pada kota tahun ke-10 dengan 15 trayek di bawah 8 ms di laptop.
- [ ] **Step 2:** Jalankan tes, lalu ubah angka di `sim/balance.gd` sampai semua lulus. Jangan mengubah syarat menang/kalah dari spec. Jika tidak tercapai dengan mengubah angka saja, berhenti dan laporkan ke pengguna.
- [ ] **Step 3:** Tulis `README.md`: cara bermain, cara menjalankan tes, dan cara membuat APK. Ekspor dengan `godot --headless --path . --export-debug "Android" build/Metronusa.apk`. Harapan: APK terbentuk dan bertanda tangan.
- [ ] **Step 4:** Jika HP terhubung lewat `adb`, minta izin pengguna untuk memasang, lalu periksa geser, zoom, membuka trayek, dan keluar-masuk aplikasi. Jika tidak, laporkan bahwa uji di HP belum dilakukan. Commit `feat: keseimbangan permainan`.
