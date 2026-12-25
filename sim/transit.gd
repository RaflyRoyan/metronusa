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
	## Transit dihitung per petak, bukan per simpul, karena banyak trayek berhenti di petak yang sama.
	## Simpul -> urutan petaknya.
	var _petak := PackedInt32Array()
	## Simpul di tiap petak, menaik.
	var _isi: Array[PackedInt32Array] = []
	## Petak lain (dan petak itu sendiri) yang bisa dicapai dengan jalan kaki, dan menitnya
	## termasuk penalti.
	var _tetangga: Array[PackedInt32Array] = []
	var _tetangga_menit: Array[PackedFloat64Array] = []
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

	func _connect_transfers() -> void:
		var urutan: Dictionary[int, int] = {}
		for a: int in _tile.size():
			if not urutan.has(_tile[a]):
				urutan[_tile[a]] = _isi.size()
				_isi.append(PackedInt32Array())
			_petak.append(urutan[_tile[a]])
			_isi[_petak[a]].append(a)
		var jauh: int = Balance.MAX_TRANSFER_WALK
		for asal: int in urutan:
			var dekat := PackedInt32Array()
			var menit := PackedFloat64Array()
			for dy: int in range(-jauh, jauh + 1):
				for dx: int in range(absi(dy) - jauh, jauh - absi(dy) + 1):
					var x: int = asal % Balance.MAP_SIZE + dx
					var tile: int = asal + dy * Balance.MAP_SIZE + dx
					if x >= 0 and x < Balance.MAP_SIZE and urutan.has(tile):
						dekat.append(urutan[tile])
						menit.append((absi(dx) + absi(dy)) * Balance.WALK_MINUTES
								+ Balance.TRANSFER_PENALTY)
			_tetangga.append(dekat)
			_tetangga_menit.append(menit)

	## Menurunkan `turun_biaya` di simpul yang lebih murah jika transit ke simpul berbiaya `naik`, dan
	## mengembalikan simpul naiknya (-1 jika tidak transit). Tiap petak cukup diwakili simpul
	## termurah dan simpul termurah dari trayek lain, karena transit ke trayek sendiri tidak
	## berguna. Seri jatuh ke simpul terkecil.
	func _transfer(naik: PackedFloat64Array, turun_biaya: PackedFloat64Array) -> PackedInt32Array:
		var jumlah: int = _isi.size()
		# Dua wakil petak p ada di urutan 2p dan 2p + 1.
		var wakil := PackedInt32Array()
		wakil.resize(2 * jumlah)
		var harga := PackedFloat64Array()
		harga.resize(2 * jumlah)
		for p: int in jumlah:
			var satu: int = -1
			var dua: int = -1
			var biaya_satu: float = INF
			var biaya_dua: float = INF
			for b: int in _isi[p]:
				var biaya: float = naik[b]
				if biaya < biaya_satu:
					if satu >= 0 and _line[satu] != _line[b]:
						dua = satu
						biaya_dua = biaya_satu
					satu = b
					biaya_satu = biaya
				elif biaya < biaya_dua and _line[satu] != _line[b]:
					dua = b
					biaya_dua = biaya
			wakil[2 * p] = satu
			wakil[2 * p + 1] = dua
			harga[2 * p] = biaya_satu
			harga[2 * p + 1] = biaya_dua

		var lanjut := PackedInt32Array()
		lanjut.resize(_tile.size())
		lanjut.fill(-1)
		for p: int in jumlah:
			var satu: int = -1
			var dua: int = -1
			var biaya_satu: float = INF
			var biaya_dua: float = INF
			var menit: PackedFloat64Array = _tetangga_menit[p]
			var i: int = 0
			for q: int in _tetangga[p]:
				for k: int in range(2 * q, 2 * q + 2):
					var biaya: float = menit[i] + harga[k]
					if biaya > biaya_dua or biaya == INF:
						break
					var b: int = wakil[k]
					if biaya < biaya_satu or (biaya == biaya_satu and b < satu):
						if satu >= 0 and _line[satu] != _line[b]:
							dua = satu
							biaya_dua = biaya_satu
						satu = b
						biaya_satu = biaya
					elif _line[satu] != _line[b] and (biaya < biaya_dua or b < dua):
						dua = b
						biaya_dua = biaya
				i += 1
			if satu < 0:
				continue
			for a: int in _isi[p]:
				var sendiri: bool = _line[a] == _line[satu]
				var biaya: float = biaya_dua if sendiri else biaya_satu
				if biaya < turun_biaya[a]:
					turun_biaya[a] = biaya
					lanjut[a] = dua if sendiri else satu
		return lanjut

	## Rute termurah antara dua petak zona, atau null jika tidak ada.
	func find(from: int, to: int) -> Trip:
		var asal: Array = _near(from)
		var simpul: PackedInt32Array = asal[0]
		if simpul.is_empty():
			return null
		var tujuan: Tujuan = _towards(to)
		var kaki: PackedFloat64Array = asal[1]
		var terbaik: float = INF
		var pilihan: int = -1
		var turun: int = -1
		for i: int in simpul.size():
			# Lapis teratas hanya perlu dihitung di halte sekitar asal.
			var b: int = simpul[i]
			var a: int = _alight(tujuan.turun_biaya, b)
			if a < 0:
				continue
			var biaya: float = kaki[i] + (tujuan.turun_biaya[a] + absf(_at[a] - _at[b]) + _naik[b])
			if biaya < terbaik:
				terbaik = biaya
				pilihan = i
				turun = a
		if pilihan < 0:
			return null
		return _trip(tujuan, simpul[pilihan], turun, kaki[pilihan], to)

	## Tempat turun termurah jika naik di simpul b, atau -1.
	func _alight(turun_biaya: PackedFloat64Array, b: int) -> int:
		var terbaik: float = INF
		var pilihan: int = -1
		for a: int in range(_awal[b], _akhir[b]):
			var biaya: float = turun_biaya[a] + absf(_at[a] - _at[b])
			if biaya < terbaik and _tile[a] != _tile[b]:
				terbaik = biaya
				pilihan = a
		return pilihan

	func _trip(tujuan: Tujuan, b: int, a: int, jalan_awal: float, to: int) -> Trip:
		var t := Trip.new()
		t.walk = jalan_awal
		var lapis: int = Balance.MAX_TRANSFERS
		while true:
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
			a = tujuan.turun[lapis][b]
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
		for lapis: int in Balance.MAX_TRANSFERS:
			var naik := PackedFloat64Array()
			naik.resize(jumlah)
			var turun := PackedInt32Array()
			turun.resize(jumlah)
			# Simpul di trayek b yang masih bisa melanjutkan perjalanan setelah turun.
			var berguna := PackedInt32Array()
			for b: int in jumlah:
				if b == _awal[b]:
					berguna.clear()
					for a: int in range(_awal[b], _akhir[b]):
						if turun_biaya[a] < INF:
							berguna.append(a)
				var terbaik: float = INF
				var pilihan: int = -1
				var tile: int = _tile[b]
				var menit: float = _at[b]
				for a: int in berguna:
					var biaya: float = turun_biaya[a] + absf(_at[a] - menit)
					if biaya < terbaik and _tile[a] != tile:
						terbaik = biaya
						pilihan = a
				naik[b] = terbaik + _naik[b]
				turun[b] = pilihan
			tujuan.turun.append(turun)
			# Untuk satu kendaraan lagi: berjalan ke tujuan, atau transit ke lapis ini.
			turun_biaya = langsung.duplicate()
			tujuan.lanjut.append(_transfer(naik, turun_biaya))
		tujuan.turun_biaya = turun_biaya
		_tujuan[to] = tujuan
		return tujuan


## Rute terbaik menuju satu petak, per lapis. Lapis n boleh transit n kali lagi. Lapis teratas
## dihitung find(), karena hanya halte di sekitar asal yang membutuhkannya.
class Tujuan:
	## Simpul tempat turun jika naik di simpul ini.
	var turun: Array[PackedInt32Array] = []
	## Setelah turun di simpul ini pada lapis n + 1: simpul naik di lapis n, atau -1 jika
	## berjalan ke tujuan.
	var lanjut: Array[PackedInt32Array] = []
	## Biaya termurah setelah turun di simpul ini pada lapis teratas.
	var turun_biaya: PackedFloat64Array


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
