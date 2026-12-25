class_name Demand extends RefCounted
## Pilihan warga antara motor dan angkutan umum, muatan trayek, dan beban jalan.

## Nama zona untuk pemain, diurutkan sesuai GameState.ZoneKind.
const NAMA_ZONA: Array[String] = ["Permukiman", "Perkantoran", "Pasar", "Sekolah"]


## Membentuk kelompok warga (zona rumah ke zona tujuan). Kelompok yang sudah ada hanya
## diperbarui jumlah perjalanannya. Kelompok baru langsung dihitung rutenya.
static func build_groups(s: GameState) -> void:
	var lama := {}
	for g: GameState.Group in s.groups:
		lama[Vector2i(g.from, g.to)] = g
	var rumah: Array[GameState.Zone] = s.zones.filter(
			func(z: GameState.Zone) -> bool: return z.kind == GameState.ZoneKind.RUMAH)
	var tujuan: Array[GameState.Zone] = s.zones.filter(
			func(z: GameState.Zone) -> bool: return z.kind != GameState.ZoneKind.RUMAH)
	var semua: Array[GameState.Group] = []
	var baru: Array[GameState.Group] = []
	@warning_ignore("integer_division")
	var jatah: int = mini(tujuan.size(), Balance.MAX_GROUPS / maxi(1, rumah.size()))
	for asal: GameState.Zone in rumah:
		# Dipilih menurut jarak saja, supaya pasangannya tidak berganti saat kota tumbuh.
		tujuan.sort_custom(func(a: GameState.Zone, b: GameState.Zone) -> bool:
			var ja: int = Transit.distance(asal.tile, a.tile)
			var jb: int = Transit.distance(asal.tile, b.tile)
			return ja < jb or (ja == jb and a.id < b.id))
		var bobot := PackedFloat64Array()
		var total: float = 0.0
		for i: int in jatah:
			bobot.append(tujuan[i].size
					/ (1.0 + Transit.distance(asal.tile, tujuan[i].tile) / Balance.DISTANCE_DECAY))
			total += bobot[i]
		for i: int in jatah:
			var kunci := Vector2i(asal.id, tujuan[i].id)
			var g: GameState.Group = lama.get(kunci)
			if g == null:
				g = GameState.Group.new()
				g.from = asal.id
				g.to = tujuan[i].id
				baru.append(g)
			g.trips = asal.size * Balance.TRIPS_PER_SIZE * bobot[i] / total
			semua.append(g)
	s.groups = semua
	if not baru.is_empty():
		_refresh(s, baru)
		for g: GameState.Group in baru:
			g.share = maxf(0.0, _target(g))


## Menghitung ulang rute semua kelompok, saat jalan tutup atau terbuka lagi.
static func refresh_all(s: GameState) -> void:
	_refresh(s, s.groups)


## Salinan semua kelompok dengan rute yang dihitung ulang sekarang. State tidak berubah, jadi aman
## untuk tampilan.
static func preview(s: GameState) -> Array[GameState.Group]:
	var hasil: Array[GameState.Group] = []
	for g: GameState.Group in s.groups:
		var salinan := GameState.Group.new()
		salinan.from = g.from
		salinan.to = g.to
		salinan.trips = g.trips
		salinan.share = g.share
		salinan.carried = g.carried
		hasil.append(salinan)
	_refresh(s, hasil)
	return hasil


## Satu periode: hitung ulang rute bergiliran, geser pilihan warga, angkut penumpang,
## lalu tulis beban jalan.
static func assign(s: GameState) -> void:
	var jalan := {}
	for line: GameState.Line in s.lines:
		if Transit.is_running(s, line):
			jalan[line.id] = line
	var giliran: int = (s.day + s.period) % Balance.REFRESH_SLOTS
	var ulang: Array[GameState.Group] = []
	for i: int in s.groups.size():
		var g: GameState.Group = s.groups[i]
		var perlu: bool = i % Balance.REFRESH_SLOTS == giliran \
				or (g.share > 0.0 and g.transit_cost < 0.0)
		for id: int in g.lines:
			perlu = perlu or not jalan.has(id)
		if perlu:
			ulang.append(g)
	# Beban jalan baru ditulis ulang di akhir, jadi satu hitungan cukup untuk semuanya.
	var lambat: PackedFloat64Array = Roads.slowdowns(s)
	if not ulang.is_empty():
		_refresh(s, ulang, lambat)

	# Permintaan dihitung per trayek dulu, supaya hasilnya tidak bergantung urutan kelompok.
	var porsi_periode: float = Balance.PERIOD_SHARE[s.period]
	var orang := PackedFloat64Array()
	orang.resize(s.groups.size())
	var minat := PackedFloat64Array()
	minat.resize(s.groups.size())
	var permintaan := {}
	for i: int in s.groups.size():
		var g: GameState.Group = s.groups[i]
		orang[i] = g.trips * porsi_periode * Events.trip_factor(s, g)
		if g.transit_cost < 0.0:
			g.share = 0.0
			continue
		g.share += Balance.SHARE_ADJUST * (_target(g) - g.share)
		minat[i] = orang[i] * g.share
		for id: int in g.lines:
			permintaan[id] = permintaan.get(id, 0.0) + minat[i]

	# Headway memakai beban periode sebelumnya, jadi dihitung sebelum beban ditulis ulang.
	var lewat := {}
	var rasio := {}
	for id: int in jalan:
		var line: GameState.Line = jalan[id]
		# Jumlah kendaraan lewat di satu titik, kedua arah.
		lewat[id] = 2.0 * Balance.PERIOD_MINUTES / Transit.headway(s, line, lambat)
		var diminta: float = permintaan.get(id, 0.0)
		var muat: float = lewat[id] * Balance.VEHICLE_CAPACITY[line.mode]
		rasio[id] = muat / diminta if diminta > muat else 1.0

	var beban := PackedFloat64Array()
	beban.resize(s.road_load.size())
	var naik := {}
	for i: int in s.groups.size():
		var g: GameState.Group = s.groups[i]
		if g.motor_cost < 0.0 and g.transit_cost < 0.0:
			continue
		var bagian: float = 1.0
		for id: int in g.lines:
			bagian = minf(bagian, rasio[id])
		g.carried = bagian
		var terangkut: float = minat[i] * bagian
		for id: int in g.lines:
			naik[id] = naik.get(id, 0.0) + terangkut
		s.trips_today += orang[i]
		s.transit_trips_today += terangkut
		# Tanpa rute motor, yang tidak terangkut tetap dihitung di trips_today sebagai
		# permintaan yang tidak terlayani.
		for tile: int in g.motor_path:
			beban[tile] += orang[i] - terangkut

	for id: int in naik:
		var line: GameState.Line = jalan[id]
		# Toleransi kecil supaya galat pecahan tidak menghilangkan satu penumpang.
		var penumpang: int = floori(naik[id] + 0.000001)
		line.riders_today += penumpang
		line.income_today += penumpang * line.fare

	for id: int in jalan:
		var line: GameState.Line = jalan[id]
		if line.mode == GameState.Mode.KERETA:
			continue
		for tile: int in line.path:
			if line.mode == GameState.Mode.BUS and s.bus_lane[tile] == 1:
				continue
			beban[tile] += lewat[id] * Balance.VEHICLE_ROAD_USE[line.mode]

	s.road_load = beban
	s.avg_speed = Roads.average_speed(s)


## Porsi angkutan umum rata-rata selama riwayat, 0 sampai 1.
static func share(s: GameState) -> float:
	if s.share_history.is_empty():
		return 0.0
	var total: float = 0.0
	for nilai: float in s.share_history:
		total += nilai
	return total / s.share_history.size()


## Trayek yang tidak memuat semua peminatnya, sebagai id -> true. Jika sebagian penggunanya
## terangkut semua, yang penuh adalah trayek lain di perjalanan transit.
static func full_lines(s: GameState) -> Dictionary:
	var penuh := {}
	var longgar := {}
	for g: GameState.Group in s.groups:
		for id: int in g.lines:
			if g.carried < 1.0:
				penuh[id] = true
			else:
				longgar[id] = true
	for id: int in longgar:
		penuh.erase(id)
	return penuh


## Alasan pilihan satu kelompok, untuk ditampilkan ke pemain.
static func explain(s: GameState, g: GameState.Group) -> String:
	var judul: String = "%s ke %s. " % [
			NAMA_ZONA[s.zones[g.from].kind], NAMA_ZONA[s.zones[g.to].kind]]
	var motor: String = "Tidak ada jalan untuk motor."
	if g.motor_cost >= 0.0:
		var uang: int = _motor_money(g.motor_path)
		motor = "Dengan motor %d menit, biaya %s." % [
				roundi(g.motor_cost - uang / Balance.RUPIAH_PER_MINUTE), Rupiah.full(uang)]
	if g.transit_cost < 0.0:
		var akibat: String = "Semua naik motor." if g.motor_cost >= 0.0 else "Perjalanan batal."
		return judul + motor + " Angkutan umum: tidak ada trayek yang menghubungkan. " + akibat
	var transit: int = maxi(0, g.lines.size() - 1)
	var menit: float = g.transit_cost - g.fare / Balance.RUPIAH_PER_MINUTE \
			- transit * Balance.TRANSFER_PENALTY
	var angkutan: String = " Dengan angkutan umum %d menit, tarif %s, %d kali transit." % [
			roundi(menit), Rupiah.full(g.fare), transit]
	var pilihan: String = " Satu-satunya pilihan: angkutan umum."
	if g.motor_cost >= 0.0:
		var mayoritas: String = "angkutan umum" if g.share >= 0.5 else "motor"
		var persen: int = roundi(100.0 * maxf(g.share, 1.0 - g.share))
		pilihan = " Mayoritas memilih %s (%d%%)." % [mayoritas, persen]
	if g.carried < 1.0:
		pilihan += " Kendaraan penuh, sebagian peminat tidak terangkut."
	return judul + motor + angkutan + pilihan


## Porsi angkutan umum yang dituju, atau -1 jika tidak ada rute angkutan umum.
static func _target(g: GameState.Group) -> float:
	if g.transit_cost < 0.0:
		return -1.0
	if g.motor_cost < 0.0:
		return 1.0
	return 1.0 / (1.0 + exp((g.transit_cost - g.motor_cost) / Balance.CHOICE_SCALE))


## Menghitung ulang rute dan biaya motor serta angkutan umum dengan beban jalan saat ini.
static func _refresh(s: GameState, groups: Array[GameState.Group],
		lambat: PackedFloat64Array = Roads.slowdowns(s)) -> void:
	var jalan: AStar2D = Roads.build(s, lambat)
	var angkutan: Transit.Network = Transit.build(s, lambat)
	for g: GameState.Group in groups:
		var asal: int = s.zones[g.from].tile
		var ke: int = s.zones[g.to].tile
		g.motor_path = Roads.path(jalan,
				CityMap.road_next_to(s, asal), CityMap.road_next_to(s, ke))
		g.motor_cost = -1.0
		if not g.motor_path.is_empty():
			# Satu langkah bernilai rata-rata kedua petaknya, sama seperti angkutan umum.
			var tempuh: float = 0.0
			for i: int in range(1, g.motor_path.size()):
				tempuh += Balance.MOTOR_MINUTES \
						* (lambat[g.motor_path[i - 1]] + lambat[g.motor_path[i]]) / 2.0
			g.motor_cost = tempuh + _motor_money(g.motor_path) / Balance.RUPIAH_PER_MINUTE
		var trip: Transit.Trip = angkutan.find(asal, ke)
		g.transit_cost = -1.0 if trip == null else trip.cost
		g.fare = 0 if trip == null else trip.fare
		g.lines = PackedInt32Array() if trip == null else trip.lines


static func _motor_money(path: PackedInt32Array) -> int:
	return Balance.PARKING_FEE + Balance.FUEL_PER_TILE * (path.size() - 1)
