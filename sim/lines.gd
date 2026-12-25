class_name Lines extends RefCounted
## Perintah pemain untuk trayek. Setiap perintah mengembalikan "" jika berhasil atau alasan
## penolakan. Perintah yang ditolak tidak mengubah state sama sekali.

const _KAS_KURANG := "Kas tidak cukup"
const _TIDAK_ADA := "Trayek tidak ditemukan"


## Hasil pemeriksaan halte: alasan penolakan, atau petak yang dilalui jika `alasan` kosong.
class _Rencana:
	var alasan: String
	var path: PackedInt32Array


static func find(s: GameState, id: int) -> GameState.Line:
	for line: GameState.Line in s.lines:
		if line.id == id:
			return line
	return null


## Harga halte, rel (kereta saja), dan kendaraan pertama. 0 jika halte tidak valid.
static func quote(s: GameState, mode: int, stops: PackedInt32Array) -> int:
	var rencana: _Rencana = _plan(s, mode, stops)
	if rencana.alasan != "":
		return 0
	return _price(mode, stops.size(), rencana.path.size())


static func open(s: GameState, mode: int, stops: PackedInt32Array) -> String:
	var rencana: _Rencana = _plan(s, mode, stops)
	if rencana.alasan != "":
		return rencana.alasan
	var biaya: int = _price(mode, stops.size(), rencana.path.size())
	if biaya > s.cash:
		return _KAS_KURANG
	var line := GameState.Line.new()
	line.id = s.next_line_id
	line.mode = mode as GameState.Mode
	line.stops = stops.duplicate()
	line.path = rencana.path
	line.fleet = 1
	line.fare = Balance.DEFAULT_FARE[mode]
	line.opened_day = s.day
	s.next_line_id += 1
	s.lines.append(line)
	s.cash -= biaya
	if Events.triggers_demo(s, mode, stops):
		Events.start(s, GameState.EventKind.DEMO)
	return ""


## Biaya mengganti halte trayek ini dengan `stops`. 0 jika halte tidak valid atau tanpa biaya.
static func quote_change(s: GameState, line: GameState.Line, stops: PackedInt32Array) -> int:
	var rencana: _Rencana = _plan(s, line.mode, stops)
	if rencana.alasan != "":
		return 0
	return _change_price(line, stops.size(), rencana.path.size())


## Biaya operasional satu hari, termasuk perawatan rel.
static func daily_cost(line: GameState.Line) -> int:
	var biaya: int = line.fleet * Balance.VEHICLE_DAILY_COST[line.mode]
	if line.mode == GameState.Mode.KERETA:
		biaya += line.path.size() * Balance.RAIL_UPKEEP_PER_TILE
	return biaya


## Hanya selisih harga yang positif yang dibayar, tanpa pengembalian.
static func set_stops(s: GameState, id: int, stops: PackedInt32Array) -> String:
	var line: GameState.Line = find(s, id)
	if line == null:
		return _TIDAK_ADA
	var rencana: _Rencana = _plan(s, line.mode, stops)
	if rencana.alasan != "":
		return rencana.alasan
	var biaya: int = _change_price(line, stops.size(), rencana.path.size())
	if biaya > 0 and biaya > s.cash:
		return _KAS_KURANG
	line.path = rencana.path
	line.stops = stops.duplicate()
	s.cash -= biaya
	_forget(s, id)
	if Events.triggers_demo(s, line.mode, stops):
		Events.start(s, GameState.EventKind.DEMO)
	return ""


static func set_fleet(s: GameState, id: int, n: int) -> String:
	var line: GameState.Line = find(s, id)
	if line == null:
		return _TIDAK_ADA
	if n < 0 or n > Balance.MAX_FLEET:
		return "Armada harus 0 sampai %d" % Balance.MAX_FLEET
	var tambahan: int = n - line.fleet
	if tambahan > 0:
		var biaya: int = tambahan * Balance.VEHICLE_PRICE[line.mode]
		if biaya > s.cash:
			return _KAS_KURANG
		s.cash -= biaya
	else:
		s.cash += refund(line.mode, -tambahan)
	line.fleet = n
	return ""


static func set_fare(s: GameState, id: int, rupiah: int) -> String:
	var line: GameState.Line = find(s, id)
	if line == null:
		return _TIDAK_ADA
	if rupiah < 0 or rupiah > Balance.MAX_FARE:
		return "Tarif harus %s sampai %s" % [Rupiah.full(0), Rupiah.full(Balance.MAX_FARE)]
	line.fare = rupiah
	return ""


static func remove(s: GameState, id: int) -> String:
	var line: GameState.Line = find(s, id)
	if line == null:
		return _TIDAK_ADA
	# Pendapatan dan biaya hari yang berjalan dilunasi sekarang, karena trayek tidak ikut tutup buku.
	s.cash += refund(line.mode, line.fleet) + line.income_today - daily_cost(line)
	s.lines.erase(line)
	_forget(s, id)
	if line.mode == GameState.Mode.ANGKOT:
		Events.start(s, GameState.EventKind.DEMO)
	return ""


## Hanya petak yang belum berjalur khusus yang dibayar. Mencabut tidak mengembalikan uang.
static func set_bus_lane(s: GameState, tiles: PackedInt32Array, on: bool) -> String:
	var baru := {}
	for tile: int in tiles:
		if tile < 0 or tile >= s.road.size() or s.road[tile] == 0:
			return "Jalur khusus hanya bisa di jalan"
		if on and s.bus_lane[tile] == 0:
			baru[tile] = true
	var biaya: int = baru.size() * Balance.BUS_LANE_PRICE
	if biaya > 0 and biaya > s.cash:
		return _KAS_KURANG
	for tile: int in tiles:
		s.bus_lane[tile] = 1 if on else 0
	s.cash -= biaya
	return ""


static func _plan(s: GameState, mode: int, stops: PackedInt32Array) -> _Rencana:
	var rencana := _Rencana.new()
	rencana.alasan = _check_stops(s, mode, stops)
	if rencana.alasan != "":
		return rencana
	rencana.path = route(s, mode, stops)
	# Hanya rute jalan yang bisa kosong. Rel selalu tersambung.
	if rencana.path.is_empty():
		rencana.alasan = "Tidak ada jalan yang menghubungkan halte"
	return rencana


## Pemeriksaan halte satu per satu, tanpa mencari rute.
static func _check_stops(s: GameState, mode: int, stops: PackedInt32Array) -> String:
	if not GameState.Mode.values().has(mode):
		return "Jenis angkutan tidak dikenal"
	if stops.size() < 2:
		return "Trayek butuh minimal 2 halte"
	for i: int in stops.size():
		var tile: int = stops[i]
		if tile < 0 or tile >= s.road.size():
			return "Halte berada di luar peta"
		if i > 0 and tile == stops[i - 1]:
			return "Dua halte berurutan tidak boleh sama"
		if mode == GameState.Mode.KERETA:
			continue
		if s.road[tile] == 0:
			return "Halte harus berada di jalan"
		if Roads.is_closed(s, tile):
			return "Halte sedang kebanjiran"
	return ""


## Petak yang dilalui trayek, atau kosong jika ada ruas tanpa rute. Butuh minimal satu halte dan
## semua halte di dalam peta.
static func route(s: GameState, mode: int, stops: PackedInt32Array) -> PackedInt32Array:
	var rute := PackedInt32Array([stops[0]])
	var net: AStar2D = null if mode == GameState.Mode.KERETA else Roads.build(s)
	for i: int in range(1, stops.size()):
		var ruas: PackedInt32Array = _rail(stops[i - 1], stops[i]) if net == null \
				else Roads.path(net, stops[i - 1], stops[i])
		if ruas.is_empty():
			return PackedInt32Array()
		# Petak pertama ruas sudah ada di ujung ruas sebelumnya.
		rute.append_array(ruas.slice(1))
	return rute


## Rel dari `from` ke `to` termasuk keduanya: mendatar dulu, lalu tegak.
static func _rail(from: int, to: int) -> PackedInt32Array:
	var lebar: int = Balance.MAP_SIZE
	var rel := PackedInt32Array([from])
	var tile: int = from
	while tile % lebar != to % lebar:
		tile += signi(to % lebar - tile % lebar)
		rel.append(tile)
	while tile != to:
		tile += signi(to - tile) * lebar
		rel.append(tile)
	return rel


static func _price(mode: int, stop_count: int, path_size: int) -> int:
	var rel: int = path_size * Balance.RAIL_PRICE_PER_TILE if mode == GameState.Mode.KERETA else 0
	return stop_count * Balance.STOP_PRICE[mode] + rel + Balance.VEHICLE_PRICE[mode]


## Selisih harga yang harus dibayar. Harga lama dihitung dari data trayek, karena halte lamanya
## bisa saja sedang kebanjiran.
static func _change_price(line: GameState.Line, stop_count: int, path_size: int) -> int:
	return maxi(0, _price(line.mode, stop_count, path_size)
			- _price(line.mode, line.stops.size(), line.path.size()))


## Uang yang kembali jika `vehicles` kendaraan dijual.
static func refund(mode: int, vehicles: int) -> int:
	@warning_ignore("integer_division")
	return vehicles * Balance.VEHICLE_PRICE[mode] * Balance.VEHICLE_REFUND_PERCENT / 100


## Menghapus rujukan warga ke trayek yang diubah atau dihapus.
static func _forget(s: GameState, id: int) -> void:
	for group: GameState.Group in s.groups:
		if group.lines.has(id):
			group.lines = PackedInt32Array()
			group.transit_cost = -1.0
