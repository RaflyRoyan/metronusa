class_name CityMap extends RefCounted
## Peta awal kota dan pertumbuhannya.

## Ruas jalan lurus (x1, y1, x2, y2), ujungnya ikut terisi.
const JALAN: Array[Vector4i] = [
	# Jalan lingkar utara yang berkelok.
	Vector4i(4, 3, 12, 3), Vector4i(12, 3, 12, 5), Vector4i(12, 5, 22, 5),
	Vector4i(22, 3, 22, 5), Vector4i(22, 3, 27, 3),
	# Jalan melintang.
	Vector4i(2, 9, 19, 9), Vector4i(19, 8, 29, 8), Vector4i(2, 14, 29, 14),
	Vector4i(9, 18, 27, 18),
	# Jalan selatan.
	Vector4i(3, 25, 10, 25), Vector4i(10, 24, 10, 25), Vector4i(10, 24, 16, 24),
	Vector4i(16, 24, 16, 26), Vector4i(16, 26, 27, 26), Vector4i(4, 29, 14, 29),
	# Jalan membujur.
	Vector4i(4, 3, 4, 29), Vector4i(9, 3, 9, 29), Vector4i(14, 5, 14, 24),
	Vector4i(19, 5, 19, 20), Vector4i(19, 20, 21, 20), Vector4i(21, 20, 21, 26),
	Vector4i(24, 8, 24, 26), Vector4i(27, 3, 27, 26), Vector4i(29, 8, 29, 14),
]

## Sabuk dataran rendah di sepanjang sungai, dari tepi barat ke tepi selatan.
const SUNGAI: Array[Rect2i] = [
	Rect2i(0, 19, 8, 3), Rect2i(7, 20, 6, 3), Rect2i(12, 21, 6, 3),
	Rect2i(16, 22, 4, 4), Rect2i(18, 25, 5, 3), Rect2i(20, 27, 4, 5),
]

## Kolom jalan layang barat: melintasi sungai tetapi tidak pernah banjir.
const KOLOM_LAYANG := 4

## Zona sebagai (x, y, jenis).
const ZONA: Array[Vector3i] = [
	# Rumah di pinggir.
	Vector3i(7, 2, GameState.ZoneKind.RUMAH), Vector3i(17, 4, GameState.ZoneKind.RUMAH),
	Vector3i(25, 2, GameState.ZoneKind.RUMAH), Vector3i(30, 11, GameState.ZoneKind.RUMAH),
	Vector3i(28, 21, GameState.ZoneKind.RUMAH), Vector3i(25, 27, GameState.ZoneKind.RUMAH),
	Vector3i(23, 25, GameState.ZoneKind.RUMAH), Vector3i(12, 30, GameState.ZoneKind.RUMAH),
	Vector3i(6, 28, GameState.ZoneKind.RUMAH), Vector3i(3, 23, GameState.ZoneKind.RUMAH),
	Vector3i(2, 15, GameState.ZoneKind.RUMAH), Vector3i(2, 8, GameState.ZoneKind.RUMAH),
	Vector3i(3, 6, GameState.ZoneKind.RUMAH),
	# Kantor dan pasar di tengah.
	Vector3i(13, 13, GameState.ZoneKind.KANTOR), Vector3i(15, 11, GameState.ZoneKind.KANTOR),
	Vector3i(17, 13, GameState.ZoneKind.KANTOR), Vector3i(18, 10, GameState.ZoneKind.KANTOR),
	Vector3i(15, 15, GameState.ZoneKind.KANTOR),
	Vector3i(13, 10, GameState.ZoneKind.PASAR), Vector3i(18, 15, GameState.ZoneKind.PASAR),
	Vector3i(11, 17, GameState.ZoneKind.PASAR),
	# Sekolah di antaranya.
	Vector3i(7, 10, GameState.ZoneKind.SEKOLAH), Vector3i(23, 10, GameState.ZoneKind.SEKOLAH),
	Vector3i(10, 23, GameState.ZoneKind.SEKOLAH), Vector3i(23, 17, GameState.ZoneKind.SEKOLAH),
]


## Mengisi peta awal. Hasilnya selalu sama dan tidak memakai pengacak.
static func create(s: GameState) -> void:
	var lebar: int = Balance.MAP_SIZE
	var petak: int = lebar * lebar
	s.road = PackedByteArray()
	s.road.resize(petak)
	s.low = PackedByteArray()
	s.low.resize(petak)
	s.bus_lane = PackedByteArray()
	s.bus_lane.resize(petak)
	s.road_load = PackedFloat64Array()
	s.road_load.resize(petak)

	for ruas: Vector4i in JALAN:
		for y in range(ruas.y, ruas.w + 1):
			for x in range(ruas.x, ruas.z + 1):
				s.road[y * lebar + x] = 1
	for daerah: Rect2i in SUNGAI:
		for y in range(daerah.position.y, daerah.end.y):
			for x in range(daerah.position.x, daerah.end.x):
				if x != KOLOM_LAYANG:
					s.low[y * lebar + x] = 1

	s.zones.clear()
	for data: Vector3i in ZONA:
		var zona := GameState.Zone.new()
		zona.id = s.zones.size()
		zona.tile = data.y * lebar + data.x
		zona.kind = data.z as GameState.ZoneKind
		zona.size = Balance.ZONE_SIZE[data.z]
		s.zones.append(zona)


## Pertumbuhan satu bulan: tiap zona membesar 0,5 sampai 1,5 kali rata-rata.
static func grow(s: GameState) -> void:
	for zona: GameState.Zone in s.zones:
		zona.size *= 1.0 + Balance.GROWTH_PER_MONTH * (0.5 + Rng.next(s))


## Petak jalan terbuka bernomor terkecil di sebelah `tile`, atau -1.
static func road_next_to(s: GameState, tile: int) -> int:
	var lebar: int = Balance.MAP_SIZE
	var x: int = tile % lebar
	# Urut dari nomor petak terkecil: atas, kiri, kanan, bawah.
	var calon: Array[int] = [
		tile - lebar,
		tile - 1 if x > 0 else -1,
		tile + 1 if x < lebar - 1 else -1,
		tile + lebar,
	]
	for t: int in calon:
		if t >= 0 and t < s.road.size() and s.road[t] == 1 and not _kebanjiran(s, t):
			return t
	return -1


static func _kebanjiran(s: GameState, tile: int) -> bool:
	return s.events.any(func(e: GameState.Event) -> bool:
		return e.kind == GameState.EventKind.BANJIR and e.start_day <= s.day \
				and s.day < e.end_day and e.tiles.has(tile))
