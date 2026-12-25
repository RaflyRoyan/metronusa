class_name Transit extends RefCounted
## Rute angkutan umum termasuk transit.


## Satu perjalanan. `lines`, `board`, dan `alight` berisi satu entri per kendaraan yang dinaiki:
## id trayek, petak halte naik, dan petak halte turun.
class Trip:
	var cost: float
	## Menit jalan kaki, termasuk saat transit.
	var walk: float
	## Jumlah setengah headway semua trayek yang dinaiki.
	var wait: float
	var ride: float
	var transfers: int
	var fare: int
	var lines: PackedInt32Array
	var board: PackedInt32Array
	var alight: PackedInt32Array


## Jaringan pada saat `build`. Setiap simpul adalah satu halte pada satu trayek yang beroperasi,
## diurutkan menurut id trayek lalu urutan halte, sehingga seri selalu jatuh ke id terkecil.
##
## Rute terbaik ke satu tujuan dicari mundur, satu lapis per kendaraan yang dinaiki, lalu disimpan
## karena tujuan yang sama ditanyakan dari banyak asal.
class Network:
	var _tile := PackedInt32Array()
	## Menit tempuh dari ujung trayek sampai halte ini.
	var _at := PackedFloat64Array()
	var _line := PackedInt32Array()
	var _fare := PackedInt32Array()
	var _wait := PackedFloat64Array()
	## Menit tunggu ditambah tarif yang sudah dijadikan menit.
	var _naik := PackedFloat64Array()
	## Simpul trayek yang sama berada di [_awal, _akhir).
	var _awal := PackedInt32Array()
	var _akhir := PackedInt32Array()
	## Simpul trayek lain yang bisa dicapai dengan jalan kaki, dan menitnya termasuk penalti.
	var _dekat: Array[PackedInt32Array] = []
	var _dekat_menit: Array[PackedFloat64Array] = []
	## Petak -> [simpul yang terjangkau jalan kaki, menitnya].
	var _sekitar := {}
	## Petak tujuan -> Tujuan.
	var _tujuan := {}

	func _add_line(line: GameState.Line, menit: PackedFloat64Array) -> void:
		var awal: int = _tile.size()
		var tunggu: float = Transit._headway_of(line, menit) / 2.0
		var posisi: int = 0
		for i: int in line.stops.size():
			# Path bisa melewati satu petak dua kali, jadi halte dicari berurutan.
			while line.path[posisi] != line.stops[i]:
				posisi += 1
			_tile.append(line.stops[i])
			_at.append(menit[posisi])
			_line.append(line.id)
			_fare.append(line.fare)
			_wait.append(tunggu)
			_naik.append(tunggu + line.fare / Balance.RUPIAH_PER_MINUTE)
			_awal.append(awal)
			_akhir.append(awal + line.stops.size())

	## Jarak bersifat dua arah, jadi tiap pasangan cukup diperiksa sekali. Urutan tetangga tetap
	## menaik, sehingga seri tetap jatuh ke id terkecil.
	func _connect_transfers() -> void:
		var jumlah: int = _tile.size()
		for i: int in jumlah:
			_dekat.append(PackedInt32Array())
			_dekat_menit.append(PackedFloat64Array())
		for a: int in jumlah:
			for b: int in range(_akhir[a], jumlah):
				var jarak: int = Transit.distance(_tile[a], _tile[b])
				if jarak <= Balance.MAX_TRANSFER_WALK:
					var menit: float = jarak * Balance.WALK_MINUTES + Balance.TRANSFER_PENALTY
					_dekat[a].append(b)
					_dekat_menit[a].append(menit)
					_dekat[b].append(a)
					_dekat_menit[b].append(menit)

	## Rute termurah antara dua petak zona, atau null jika tidak ada.
	func find(from: int, to: int) -> Trip:
		var asal: Array = _near(from)
		var simpul: PackedInt32Array = asal[0]
		if simpul.is_empty():
			return null
		var tujuan: Tujuan = _towards(to)
		var lapis: int = Balance.MAX_TRANSFERS
		var naik: PackedFloat64Array = tujuan.naik[lapis]
		var kaki: PackedFloat64Array = asal[1]
		var terbaik: float = INF
		var pilihan: int = -1
		for i: int in simpul.size():
			var biaya: float = kaki[i] + naik[simpul[i]]
			if biaya < terbaik:
				terbaik = biaya
				pilihan = i
		if pilihan < 0:
			return null
		return _trip(tujuan, simpul[pilihan], kaki[pilihan], to)

	func _trip(tujuan: Tujuan, b: int, jalan_awal: float, to: int) -> Trip:
		var t := Trip.new()
		t.walk = jalan_awal
		var lapis: int = Balance.MAX_TRANSFERS
		while true:
			var a: int = tujuan.turun[lapis][b]
			t.lines.append(_line[b])
			t.board.append(_tile[b])
			t.alight.append(_tile[a])
			t.wait += _wait[b]
			t.ride += absf(_at[a] - _at[b])
			t.fare += _fare[b]
			# Lapis 0 tidak punya lanjutan.
			var c: int = tujuan.lanjut[lapis - 1][a] if lapis > 0 else -1
			if c < 0:
				t.walk += Transit.distance(_tile[a], to) * Balance.WALK_MINUTES
				break
			t.walk += Transit.distance(_tile[a], _tile[c]) * Balance.WALK_MINUTES
			b = c
			lapis -= 1
		t.transfers = t.lines.size() - 1
		t.cost = t.walk + t.wait + t.ride + Balance.TRANSFER_PENALTY * t.transfers \
				+ t.fare / Balance.RUPIAH_PER_MINUTE
		return t

	func _near(tile: int) -> Array:
		if not _sekitar.has(tile):
			var simpul := PackedInt32Array()
			var menit := PackedFloat64Array()
			for i: int in _tile.size():
				var jarak: int = Transit.distance(tile, _tile[i])
				if jarak <= Balance.MAX_STOP_WALK:
					simpul.append(i)
					menit.append(jarak * Balance.WALK_MINUTES)
			_sekitar[tile] = [simpul, menit]
		return _sekitar[tile]

	func _towards(to: int) -> Tujuan:
		if _tujuan.has(to):
			return _tujuan[to]
		var jumlah: int = _tile.size()
		# Biaya setelah turun di tiap simpul. Mula-mula hanya boleh berjalan ke tujuan.
		var langsung := PackedFloat64Array()
		langsung.resize(jumlah)
		langsung.fill(INF)
		var asal: Array = _near(to)
		var simpul: PackedInt32Array = asal[0]
		var kaki: PackedFloat64Array = asal[1]
		for i: int in simpul.size():
			langsung[simpul[i]] = kaki[i]

		var tujuan := Tujuan.new()
		var turun_biaya: PackedFloat64Array = langsung
		for lapis: int in Balance.MAX_TRANSFERS + 1:
			var naik := PackedFloat64Array()
			naik.resize(jumlah)
			var turun := PackedInt32Array()
			turun.resize(jumlah)
			for b: int in jumlah:
				var terbaik: float = INF
				var pilihan: int = -1
				var tile: int = _tile[b]
				var menit: float = _at[b]
				for a: int in range(_awal[b], _akhir[b]):
					var biaya: float = turun_biaya[a] + absf(_at[a] - menit)
					if biaya < terbaik and _tile[a] != tile:
						terbaik = biaya
						pilihan = a
				naik[b] = terbaik + _naik[b]
				turun[b] = pilihan
			tujuan.naik.append(naik)
			tujuan.turun.append(turun)
			if lapis == Balance.MAX_TRANSFERS:
				break
			# Untuk satu kendaraan lagi: berjalan ke tujuan, atau transit ke lapis ini.
			turun_biaya = langsung.duplicate()
			var lanjut := PackedInt32Array()
			lanjut.resize(jumlah)
			lanjut.fill(-1)
			for a: int in jumlah:
				var dekat: PackedInt32Array = _dekat[a]
				var menit: PackedFloat64Array = _dekat_menit[a]
				for i: int in dekat.size():
					var biaya: float = menit[i] + naik[dekat[i]]
					if biaya < turun_biaya[a]:
						turun_biaya[a] = biaya
						lanjut[a] = dekat[i]
			tujuan.lanjut.append(lanjut)
		_tujuan[to] = tujuan
		return tujuan


## Rute terbaik menuju satu petak, per lapis. Lapis n boleh transit n kali lagi.
class Tujuan:
	## Biaya termurah jika naik di simpul ini (belum termasuk jalan kaki ke halte).
	var naik: Array[PackedFloat64Array] = []
	## Simpul tempat turun.
	var turun: Array[PackedInt32Array] = []
	## Setelah turun di simpul ini pada lapis n + 1: simpul naik di lapis n, atau -1 jika
	## berjalan ke tujuan.
	var lanjut: Array[PackedInt32Array] = []


## `lambat` di sini dan di build() adalah hasil Roads.slowdowns() untuk beban saat ini.
static func headway(s: GameState, line: GameState.Line,
		lambat: PackedFloat64Array = Roads.slowdowns(s)) -> float:
	if not is_running(s, line):
		return INF
	return _headway_of(line, _minutes(s, line, lambat))


static func is_running(s: GameState, line: GameState.Line) -> bool:
	if line.fleet <= 0:
		return false
	if line.mode == GameState.Mode.ANGKOT and Events.is_active(s, GameState.EventKind.DEMO):
		return false
	if line.mode == GameState.Mode.KERETA or not Events.is_active(s, GameState.EventKind.BANJIR):
		return true
	for tile: int in line.path:
		if Roads.is_closed(s, tile):
			return false
	return true


static func build(s: GameState,
		lambat: PackedFloat64Array = Roads.slowdowns(s)) -> Network:
	var daftar: Array[GameState.Line] = s.lines.filter(
			func(line: GameState.Line) -> bool: return is_running(s, line))
	daftar.sort_custom(func(a: GameState.Line, b: GameState.Line) -> bool: return a.id < b.id)
	var net := Network.new()
	for line: GameState.Line in daftar:
		net._add_line(line, _minutes(s, line, lambat))
	net._connect_transfers()
	return net


## Menit tempuh kumulatif di tiap petak path. Satu langkah bernilai rata-rata kedua petaknya,
## supaya waktunya sama ke dua arah.
static func _minutes(s: GameState, line: GameState.Line,
		lambat: PackedFloat64Array) -> PackedFloat64Array:
	var menit := PackedFloat64Array()
	menit.resize(line.path.size())
	var dasar: float = Balance.MODE_MINUTES[line.mode]
	var kereta: bool = line.mode == GameState.Mode.KERETA
	var bus: bool = line.mode == GameState.Mode.BUS
	var sebelum: float = 0.0
	for i: int in line.path.size():
		var tile: int = line.path[i]
		# Sama dengan Roads.tile_minutes().
		var bebas: bool = kereta or (bus and s.bus_lane[tile] == 1)
		var ini: float = dasar if bebas else dasar * lambat[tile]
		if i > 0:
			menit[i] = menit[i - 1] + (sebelum + ini) / 2.0
		sebelum = ini
	return menit


## Kendaraan bolak-balik, jadi satu putaran dua kali waktu trayek. Armada harus lebih dari 0.
static func _headway_of(line: GameState.Line, menit: PackedFloat64Array) -> float:
	return 2.0 * menit[menit.size() - 1] / line.fleet


## Jarak Manhattan antara dua petak.
static func distance(a: int, b: int) -> int:
	var lebar: int = Balance.MAP_SIZE
	@warning_ignore("integer_division")
	return absi(a % lebar - b % lebar) + absi(a / lebar - b / lebar)
