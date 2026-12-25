extends RefCounted
## Pemain otomatis untuk menguji keseimbangan. Semua perubahan lewat `Lines` dengan harga penuh,
## dan keputusannya hanya memakai yang terlihat di layar: kas, lapisan kemacetan dan permintaan,
## serta penumpang, untung, dan tanda "penuh" di panel trayek. Selama ada uang, pemain ini terus
## membangun: sesudah rencananya habis, ia menyambungkan arus terbesar yang belum terangkut, dan
## setelah semua arus punya trayek langsung ia menambah trayek sejajar dari awal lagi.

const ANGKOT := GameState.Mode.ANGKOT
const BUS := GameState.Mode.BUS
const KERETA := GameState.Mode.KERETA

## Armada saat trayek dibuka, diurutkan sesuai GameState.Mode.
const _ARMADA_AWAL: Array[int] = [8, 6, 1]
## Uang yang selalu disisakan.
const _CADANGAN := 1_000_000_000
## Kas yang mengakhiri tarif nol, dan kas paling sedikit untuk membangun selama tarif nol.
const _KAS_BERHENTI_GRATIS := 3_000_000_000
const _KAS_MEMBANGUN_GRATIS := 8_000_000_000
## Perubahan tarif sebulan.
const _LANGKAH_TARIF := 1000
## Tarif terendah saat mencari untung.
const _TARIF_TERENDAH := 2000
## Lapisan kemacetan mulai mewarnai petak dari sini.
const _MACET := MapOverlay.TINGKAT[0]
## Tarif dicoba naik atau turun tiap bulan, ke arah yang menambah pendapatan.
const TARIF_MENYESUAIKAN := -1
## Tidak membangun lagi setelah rencana habis.
const BERHENTI := -1


## Cara main yang bisa diubah. Nilai awalnya dipakai semua pemain kecuali disebut lain.
class Gaya:
	## Jarak antarhalte di trayek yang dirancang sendiri, dalam petak.
	var jarak_halte: int = 6
	var armada: Array[int] = _ARMADA_AWAL.duplicate()
	var maks_trayek: int = 1000
	var maks_tarif: int = Balance.MAX_FARE
	## Sesudah hari ini, semua tarif dinolkan begitu kas melewati `kas_gratis`, dan dikembalikan
	## saat kas tinggal `_KAS_BERHENTI_GRATIS`.
	var hari_gratis: int = Balance.MAX_DAYS
	var kas_gratis: int = 50_000_000_000


class Hasil:
	var state: GameState
	var kas_terendah: int
	## Porsi 30 hari tertinggi.
	var porsi_tertinggi: float = 0.0
	## Rata-rata avg_speed tiap tahun yang selesai.
	var laju_tahunan := PackedFloat64Array()

	func ringkasan(nama: String, game_seed: int) -> String:
		return "%s seed %d: %s tahun %.1f, porsi %.0f%%, kas terendah %s" % [nama, game_seed,
				GameState.Result.find_key(state.result), state.day / (12.0 * Balance.DAYS_PER_MONTH),
				Demand.share(state) * 100.0, Rupiah.short(kas_terendah)] \
				+ ", kas akhir %s, %d trayek, porsi tertinggi %.1f%%" % [Rupiah.short(state.cash),
				state.lines.size(), porsi_tertinggi * 100.0]


## Angkot dari rumah di pinggir ke tengah kota.
static func hanya_angkot() -> Array:
	return [
		[ANGKOT, [25, 3, 22, 5, 19, 6, 19, 9, 19, 13]],
		[ANGKOT, [29, 11, 27, 8, 23, 8, 19, 9, 19, 13]],
		[ANGKOT, [24, 26, 24, 21, 24, 18, 24, 14, 19, 14]],
		[ANGKOT, [2, 9, 4, 9, 7, 9, 10, 9, 13, 9]],
		[ANGKOT, [27, 3, 27, 8, 27, 14, 24, 14, 19, 14]],
		[ANGKOT, [4, 3, 7, 3, 9, 5, 9, 9, 13, 9]],
		[ANGKOT, [27, 21, 27, 18, 23, 18, 19, 18, 18, 14]],
		[ANGKOT, [12, 29, 9, 28, 9, 23, 9, 18, 11, 18]],
		[ANGKOT, [3, 25, 9, 24, 9, 18, 14, 18, 18, 18]],
		[ANGKOT, [17, 5, 14, 7, 14, 10, 14, 13, 14, 17]],
		[ANGKOT, [6, 29, 9, 28, 9, 24, 14, 22, 14, 18, 14, 14]],
		[ANGKOT, [4, 3, 4, 6, 4, 9, 4, 14, 9, 14]],
		[ANGKOT, [2, 14, 5, 14, 9, 14, 13, 14, 17, 14]],
		[ANGKOT, [4, 23, 4, 14, 7, 14, 9, 10, 13, 9]],
	]


## Bus lintas kota yang menutup semua rumah, lalu trayek kedua di koridor yang sama.
static func hanya_bus() -> Array:
	return _bus_utama() + [
		[BUS, [2, 9, 6, 9, 10, 9, 13, 9, 17, 9, 23, 8, 29, 8, 29, 11]],
		[BUS, [24, 26, 27, 21, 27, 18, 23, 18, 19, 18, 14, 18, 11, 18]],
		[BUS, [6, 29, 9, 28, 9, 24, 14, 22, 14, 18, 14, 14]],
		[BUS, [27, 21, 27, 14, 24, 14, 24, 8, 19, 9, 14, 9]],
		[BUS, [25, 3, 27, 8, 24, 8, 19, 9, 18, 14]],
		[BUS, [4, 23, 4, 14, 4, 9, 9, 9, 13, 9]],
		[BUS, [7, 3, 12, 4, 14, 8, 14, 13, 19, 14]],
		[BUS, [12, 29, 9, 25, 14, 24, 14, 18, 17, 14]],
		[BUS, [29, 11, 27, 8, 24, 8, 24, 14, 19, 14]],
		[BUS, [3, 25, 4, 18, 9, 18, 14, 18, 18, 18]],
	]


## Bus yang pernah menang di seed 2: halte jarang, tarif dibatasi, lalu semua bus gratis di akhir.
static func gaya_bus() -> Gaya:
	var gaya := Gaya.new()
	gaya.jarak_halte = 10
	gaya.armada[BUS] = 8
	gaya.maks_trayek = 110
	gaya.maks_tarif = 12_000
	gaya.hari_gratis = 6 * 12 * Balance.DAYS_PER_MONTH
	return gaya


## Jalur pendek dari pinggir ke tengah, supaya yang pertama cepat terbeli.
static func hanya_kereta() -> Array:
	return [
		[KERETA, [17, 4, 17, 10]],
		[KERETA, [23, 17, 17, 14]],
		[KERETA, [7, 10, 14, 12]],
		[KERETA, [17, 4, 17, 13]],
		[KERETA, [30, 11, 23, 11, 18, 12, 15, 13]],
		[KERETA, [2, 11, 7, 10, 13, 12]],
		[KERETA, [24, 26, 23, 17, 18, 13]],
		[KERETA, [7, 2, 13, 11, 16, 13]],
		[KERETA, [28, 21, 23, 17, 17, 14]],
		[KERETA, [12, 29, 10, 23, 11, 17, 15, 13]],
		[KERETA, [6, 28, 3, 23, 3, 16, 11, 17]],
		[KERETA, [25, 2, 23, 10, 18, 11, 15, 13]],
	]


## Angkot pengumpan dulu, bus di jalur khusus dari semua penjuru, lalu kereta di koridor
## selatan-utara dan barat-timur yang paling ramai.
static func campuran() -> Array:
	var bus: Array = _bus_utama()
	return [
		[ANGKOT, [25, 3, 22, 5, 19, 6, 19, 9, 19, 13]],
		bus[0], bus[1], bus[2], bus[3], bus[4],
		[KERETA, [24, 26, 27, 22, 23, 17, 17, 14, 17, 10, 17, 4]],
		bus[5],
		[KERETA, [2, 11, 7, 10, 14, 12, 18, 13, 23, 11, 30, 11]],
		[BUS, [2, 9, 6, 9, 10, 9, 13, 9, 17, 9, 23, 8, 29, 8, 29, 11]],
		[KERETA, [6, 28, 12, 29, 10, 23, 11, 17, 15, 13]],
		[ANGKOT, [27, 21, 27, 18, 23, 18, 19, 18, 18, 14]],
		[KERETA, [7, 2, 3, 6, 13, 11, 16, 13]],
	]


static func _bus_utama() -> Array:
	return [
		[BUS, [2, 14, 5, 14, 9, 14, 13, 14, 17, 14, 20, 14, 24, 14, 27, 14, 29, 11]],
		[BUS, [4, 6, 4, 3, 7, 3, 9, 6, 9, 9, 13, 9, 14, 13, 18, 14]],
		[BUS, [6, 29, 4, 26, 4, 23, 4, 18, 4, 14, 9, 14, 13, 14, 17, 14]],
		[BUS, [12, 29, 9, 27, 9, 23, 9, 18, 13, 18, 14, 14, 14, 10]],
		[BUS, [24, 26, 24, 21, 24, 18, 19, 18, 18, 14, 19, 10]],
		[BUS, [25, 3, 22, 4, 17, 5, 14, 7, 14, 10, 14, 14, 12, 18]],
	]


## Memainkan satu permainan sampai selesai atau sampai hari `sampai_hari`. `rencana` berisi
## [moda, [x1, y1, x2, y2, ...]] sesuai urutan pembangunan. Sesudahnya trayek bermoda `lanjutan`
## dibangun selama ada uang. `tarif` adalah TARIF_MENYESUAIKAN atau rupiah untuk semua trayek.
static func main(game_seed: int, rencana: Array, lanjutan: int, tarif: int = TARIF_MENYESUAIKAN,
		sampai_hari: int = Balance.MAX_DAYS, gaya: Gaya = Gaya.new()) -> Hasil:
	var s: GameState = Game.create(game_seed)
	var hasil := Hasil.new()
	hasil.state = s
	hasil.kas_terendah = s.cash
	var berikutnya: int = 0
	var dilayani := {}
	var selesai: bool = false
	## Id trayek -> tarif sebelum dinolkan. Kosong jika tarif berbayar.
	var tarif_lama := {}
	## Id trayek -> [pendapatan bulan lalu, arah perubahan tarif].
	var catatan := {}
	var laju: float = 0.0
	while s.result == GameState.Result.MAIN and s.day < sampai_hari:
		# Keputusan diambil setelah jam sibuk pagi, saat tanda "penuh" terlihat.
		if s.period == 1 and s.day % 10 == 0:
			_atur_gratis(s, gaya, tarif_lama)
			var gratis: bool = not tarif_lama.is_empty()
			if s.day % Balance.DAYS_PER_MONTH == 0:
				_atur_trayek(s, tarif, catatan, selesai, gratis, gaya)
			if gratis and s.cash <= _KAS_MEMBANGUN_GRATIS:
				pass
			elif berikutnya < rencana.size():
				if _buka(s, rencana[berikutnya][0], petak(rencana[berikutnya][1]), tarif, gaya):
					berikutnya += 1
			elif lanjutan != BERHENTI and s.lines.size() < gaya.maks_trayek:
				var g: GameState.Group = _arus_terbesar(s, dilayani)
				if g == null:
					selesai = true
					dilayani.clear()
				elif _buka(s, lanjutan, _rancang(s, lanjutan, g, gaya), tarif, gaya):
					dilayani[Vector2i(g.from, g.to)] = true
		Game.step(s)
		laju += s.avg_speed
		hasil.kas_terendah = mini(hasil.kas_terendah, s.cash)
		if s.share_history.size() == Balance.HISTORY_DAYS:
			hasil.porsi_tertinggi = maxf(hasil.porsi_tertinggi, Demand.share(s))
		if s.period == 0 and s.day % (12 * Balance.DAYS_PER_MONTH) == 0:
			hasil.laju_tahunan.append(
					laju / (12 * Balance.DAYS_PER_MONTH * Balance.PERIODS_PER_DAY))
			laju = 0.0
	return hasil


## Pasangan x, y menjadi nomor petak.
static func petak(titik: Array) -> PackedInt32Array:
	var tiles := PackedInt32Array()
	for i: int in range(0, titik.size(), 2):
		tiles.append(titik[i + 1] * Balance.MAP_SIZE + titik[i])
	return tiles


## Untung semua trayek kemarin dikali sebulan, ditambah subsidi.
static func _untung_bulanan(s: GameState) -> int:
	var harian: int = 0
	for line: GameState.Line in s.lines:
		harian += line.income - line.cost
	return harian * Balance.DAYS_PER_MONTH + Balance.MONTHLY_SUBSIDY


## Kas yang boleh dibelanjakan. Saat merugi, biaya tiga bulan ke depan ikut disisakan.
static func _bebas(s: GameState) -> int:
	return s.cash - _CADANGAN - maxi(0, -3 * _untung_bulanan(s))


## Kelompok dengan sisa pengendara motor terbanyak yang belum dibuatkan trayek langsung.
static func _arus_terbesar(s: GameState, dilayani: Dictionary) -> GameState.Group:
	var terbaik: GameState.Group = null
	var terbanyak: float = 0.0
	for g: GameState.Group in s.groups:
		var naik: float = g.share * g.carried if g.transit_cost >= 0.0 else 0.0
		if g.trips * (1.0 - naik) > terbanyak and not dilayani.has(Vector2i(g.from, g.to)):
			terbanyak = g.trips * (1.0 - naik)
			terbaik = g
	return terbaik


## Trayek langsung untuk satu kelompok, dengan halte berjarak rata di sepanjang rutenya.
static func _rancang(s: GameState, mode: int, g: GameState.Group,
		gaya: Gaya) -> PackedInt32Array:
	var rute: PackedInt32Array = g.motor_path if mode != KERETA else Lines.route(s, KERETA,
			PackedInt32Array([s.zones[g.from].tile, s.zones[g.to].tile]))
	var ruas: int = maxi(1, roundi((rute.size() - 1) / float(gaya.jarak_halte)))
	var halte := PackedInt32Array()
	if rute.size() > ruas:
		for i: int in ruas + 1:
			halte.append(rute[roundi(i * (rute.size() - 1) / float(ruas))])
	return halte


## Membuka satu trayek jika terbeli lengkap dengan armada dan jalur khususnya.
static func _buka(s: GameState, mode: int, halte: PackedInt32Array, tarif: int,
		gaya: Gaya) -> bool:
	var armada: int = gaya.armada[mode]
	var biaya: int = Lines.quote(s, mode, halte)
	if biaya == 0:
		return false
	biaya += (armada - 1) * Balance.VEHICLE_PRICE[mode]
	var jalur := PackedInt32Array()
	if mode == BUS:
		jalur = _petak_macet(s, Lines.route(s, mode, halte))
		biaya += jalur.size() * Balance.BUS_LANE_PRICE
	if biaya > _bebas(s):
		return false
	_wajib(Lines.open(s, mode, halte))
	var id: int = s.lines.back().id
	_wajib(Lines.set_fleet(s, id, armada))
	_wajib(Lines.set_bus_lane(s, jalur, true))
	if tarif >= 0:
		_wajib(Lines.set_fare(s, id, tarif))
	return true


## Petak berwarna di lapisan kemacetan yang belum berjalur khusus.
static func _petak_macet(s: GameState, path: PackedInt32Array) -> PackedInt32Array:
	var macet := PackedInt32Array()
	for tile: int in path:
		if s.bus_lane[tile] == 0 and not macet.has(tile) \
				and Roads.tile_minutes(s, tile, Roads.MOTOR) >= _MACET * Balance.MOTOR_MINUTES:
			macet.append(tile)
	return macet


## Menolkan atau mengembalikan semua tarif sesuai `gaya`.
static func _atur_gratis(s: GameState, gaya: Gaya, tarif_lama: Dictionary) -> void:
	if tarif_lama.is_empty() and s.day > gaya.hari_gratis and s.cash > gaya.kas_gratis:
		for line: GameState.Line in s.lines:
			tarif_lama[line.id] = line.fare
			_wajib(Lines.set_fare(s, line.id, 0))
	elif not tarif_lama.is_empty() and s.cash < _KAS_BERHENTI_GRATIS:
		for line: GameState.Line in s.lines:
			_wajib(Lines.set_fare(s, line.id, tarif_lama.get(line.id, line.fare)))
		tarif_lama.clear()


## Pemeriksaan bulanan: armada, tarif, lalu jalur khusus. `selesai` berarti semua arus sudah
## dibuatkan trayek langsung, jadi tarif boleh turun.
static func _atur_trayek(s: GameState, tarif: int, catatan: Dictionary, selesai: bool,
		gratis: bool, gaya: Gaya) -> void:
	var penuh: Dictionary = Demand.full_lines(s)
	for line: GameState.Line in s.lines:
		if not Transit.is_running(s, line) or s.day - line.opened_day < Balance.DAYS_PER_MONTH:
			continue
		var ramai: bool = penuh.has(line.id)
		var laba: int = line.income - line.cost
		var tambah: int = mini(Balance.MAX_FLEET - line.fleet, 1 if line.mode == KERETA else 2)
		if ramai and tambah > 0 and (laba > 0 or gratis) \
				and tambah * Balance.VEHICLE_PRICE[line.mode] <= _bebas(s):
			_wajib(Lines.set_fleet(s, line.id, line.fleet + tambah))
		elif tarif == TARIF_MENYESUAIKAN and not gratis:
			_ubah_tarif(s, line, ramai, catatan, selesai, gaya.maks_tarif)
		if laba < 0 and not gratis and not ramai and line.fleet > (1 if line.mode == KERETA else 3) \
				and line.riders < 0.5 * _daya_angkut(line):
			_wajib(Lines.set_fleet(s, line.id, line.fleet - 1))
		catatan.get_or_add(line.id, [0, 1])[0] = line.income
	for line: GameState.Line in s.lines:
		if line.mode == BUS:
			var jalur: PackedInt32Array = _petak_macet(s, line.path)
			if jalur.size() * Balance.BUS_LANE_PRICE <= _bebas(s):
				_wajib(Lines.set_bus_lane(s, jalur, true))


## Tarif naik di trayek penuh. Selain itu arahnya dibalik tiap kali pendapatan turun. Jika
## `selesai` dan kas cukup, tarif diturunkan supaya porsi angkutan umum naik.
static func _ubah_tarif(s: GameState, line: GameState.Line, ramai: bool, catatan: Dictionary,
		selesai: bool, maks_tarif: int) -> void:
	var lama: Array = catatan.get_or_add(line.id, [0, 1])
	if ramai:
		lama[1] = 1
	elif line.income < lama[0]:
		lama[1] = -lama[1]
	var langkah: int = lama[1] * _LANGKAH_TARIF
	var terendah: int = _TARIF_TERENDAH
	if selesai and not ramai and _bebas(s) > 0:
		langkah = -_LANGKAH_TARIF
		terendah = 0
	_wajib(Lines.set_fare(s, line.id, clampi(line.fare + langkah, terendah, maks_tarif)))


## Penumpang sehari jika semua kendaraan selalu penuh di jalan kosong.
static func _daya_angkut(line: GameState.Line) -> float:
	var putaran: float = 2.0 * (line.path.size() - 1) * Balance.MODE_MINUTES[line.mode] / line.fleet
	return 2.0 * Balance.PERIOD_MINUTES * Balance.PERIODS_PER_DAY / putaran * Balance.VEHICLE_CAPACITY[line.mode]


## Pemain sudah memeriksa syarat dan harganya, jadi penolakan berarti pemainnya yang salah.
static func _wajib(alasan: String) -> void:
	if alasan != "":
		push_error("perintah ditolak: " + alasan)
