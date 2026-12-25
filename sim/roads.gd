class_name Roads extends RefCounted
## Kecepatan jalan, kemacetan, dan rute motor.

## Nilai `mode` untuk motor pribadi. Moda lain memakai GameState.Mode.
const MOTOR := -1


## Menit untuk melintasi satu petak dengan beban jalan periode ini.
static func tile_minutes(s: GameState, tile: int, mode: int) -> float:
	var dasar: float = Balance.MOTOR_MINUTES if mode == MOTOR else Balance.MODE_MINUTES[mode]
	if mode == GameState.Mode.KERETA:
		return dasar
	if mode == GameState.Mode.BUS and s.bus_lane[tile] == 1:
		return dasar
	return dasar * _slowdown(s, tile)


## Pengali waktu di satu petak dengan beban jalan periode ini. 1 = jalan kosong.
static func _slowdown(s: GameState, tile: int) -> float:
	var kapasitas: float = Balance.ROAD_CAPACITY
	if s.bus_lane[tile] == 1:
		kapasitas *= Balance.BUS_LANE_CAPACITY
	return minf(1.0 + Balance.CONGESTION_FACTOR
			* pow(s.road_load[tile] / kapasitas, Balance.CONGESTION_POWER), Balance.MAX_SLOWDOWN)


## Pengali waktu di semua petak. Dihitung sekali per langkah lalu dipakai bersama, karena
## pangkatnya mahal.
static func slowdowns(s: GameState) -> PackedFloat64Array:
	var hasil := PackedFloat64Array()
	hasil.resize(s.road_load.size())
	hasil.fill(1.0)
	for tile: int in s.road_load.size():
		if s.road_load[tile] > 0.0:
			hasil[tile] = _slowdown(s, tile)
	return hasil


## Jaringan jalan motor saat ini. Id titik = nomor petak, petak kebanjiran dimatikan.
## `lambat` adalah hasil slowdowns() untuk beban saat ini.
static func build(s: GameState, lambat: PackedFloat64Array = slowdowns(s)) -> AStar2D:
	var lebar: int = Balance.MAP_SIZE
	var net := AStar2D.new()
	for tile: int in s.road.size():
		if s.road[tile] == 0:
			continue
		var x: int = tile % lebar
		var y: int = floori(tile / float(lebar))
		net.add_point(tile, Vector2(x, y), Balance.MOTOR_MINUTES * lambat[tile])
		# Tetangga kiri dan atas sudah ditambahkan lebih dulu.
		if x > 0 and s.road[tile - 1] == 1:
			net.connect_points(tile, tile - 1)
		if y > 0 and s.road[tile - lebar] == 1:
			net.connect_points(tile, tile - lebar)
	for kejadian: GameState.Event in s.events:
		for tile: int in kejadian.tiles:
			if net.has_point(tile) and is_closed(s, tile):
				net.set_point_disabled(tile)
	return net


## Petak-petak rute dari `from` ke `to` termasuk keduanya, kosong jika tidak terjangkau.
static func path(net: AStar2D, from: int, to: int) -> PackedInt32Array:
	for ujung: int in [from, to]:
		if not net.has_point(ujung) or net.is_point_disabled(ujung):
			return PackedInt32Array()
	var rute := PackedInt32Array()
	for tile: int in net.get_id_path(from, to):
		rute.append(tile)
	return rute


## Kecepatan motor dibanding jalan kosong (0 sampai 1), tertimbang beban. 1 jika tanpa beban.
static func average_speed(s: GameState) -> float:
	var total: float = 0.0
	var tertimbang: float = 0.0
	var lambat: PackedFloat64Array = slowdowns(s)
	for tile: int in s.road_load.size():
		var beban: float = s.road_load[tile]
		if beban > 0.0:
			total += beban
			tertimbang += beban * Balance.MOTOR_MINUTES / (Balance.MOTOR_MINUTES * lambat[tile])
	return tertimbang / total if total > 0.0 else 1.0


## Benar jika petak ada di kejadian banjir yang sedang aktif.
static func is_closed(s: GameState, tile: int) -> bool:
	for e: GameState.Event in s.events:
		if e.kind == GameState.EventKind.BANJIR and e.berlaku(s.day) and e.tiles.has(tile):
			return true
	return false
