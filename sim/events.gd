class_name Events extends RefCounted
## Empat kejadian kota: banjir, konser, mudik, dan demo sopir angkot.


## Dipanggil tiap awal hari: membuang kejadian yang sudah lewat, lalu mungkin memulai yang baru.
static func roll(s: GameState) -> void:
	var banjir_surut: bool = false
	for i: int in range(s.events.size() - 1, -1, -1):
		if s.day >= s.events[i].end_day:
			banjir_surut = banjir_surut or s.events[i].kind == GameState.EventKind.BANJIR
			s.events.remove_at(i)
	if banjir_surut:
		Demand.refresh_all(s)

	@warning_ignore("integer_division")
	var bulan: int = s.day % (12 * Balance.DAYS_PER_MONTH) / Balance.DAYS_PER_MONTH + 1
	if bulan == Balance.MUDIK_MONTH and s.day % Balance.DAYS_PER_MONTH == 0:
		start(s, GameState.EventKind.MUDIK)
	if s.day < Balance.EVENT_GRACE_DAYS:
		return
	if Balance.FLOOD_MONTHS.has(bulan) and not is_active(s, GameState.EventKind.BANJIR) \
			and Rng.next(s) < Balance.FLOOD_CHANCE:
		start(s, GameState.EventKind.BANJIR)
	if not is_active(s, GameState.EventKind.KONSER) and Rng.next(s) < Balance.CONCERT_CHANCE:
		start(s, GameState.EventKind.KONSER)


## Memulai satu kejadian hari ini. Diam jika jenis itu sedang berlangsung. `zone` hanya dipakai
## konser; -1 berarti zona tujuan dipilih acak.
static func start(s: GameState, kind: int, zone: int = -1) -> void:
	if is_active(s, kind):
		return
	var kejadian := GameState.Event.new()
	kejadian.kind = kind as GameState.EventKind
	kejadian.start_day = s.day
	match kind:
		GameState.EventKind.BANJIR:
			kejadian.end_day = s.day + Balance.FLOOD_DAYS
			for tile: int in s.road.size():
				if s.road[tile] == 1 and s.low[tile] == 1:
					kejadian.tiles.append(tile)
		GameState.EventKind.KONSER:
			kejadian.end_day = s.day + Balance.CONCERT_DAYS
			kejadian.zone = zone if zone >= 0 else _random_destination(s)
		GameState.EventKind.MUDIK:
			kejadian.end_day = s.day + Balance.MUDIK_DAYS
		GameState.EventKind.DEMO:
			kejadian.end_day = s.day + Balance.DEMO_DAYS
	s.events.append(kejadian)
	# Rute motor tersimpan di kelompok, jadi harus langsung menghindari petak yang tutup.
	if kind == GameState.EventKind.BANJIR:
		Demand.refresh_all(s)


static func is_active(s: GameState, kind: int) -> bool:
	return s.events.any(func(e: GameState.Event) -> bool: return e.kind == kind and _berlaku(s, e))


## Pengali perjalanan kelompok ini pada periode sekarang. Beberapa kejadian saling dikalikan.
static func trip_factor(s: GameState, g: GameState.Group) -> float:
	var faktor: float = 1.0
	for e: GameState.Event in s.events:
		if not _berlaku(s, e):
			continue
		if e.kind == GameState.EventKind.KONSER and e.zone == g.to:
			faktor *= Balance.CONCERT_TRIPS
		elif e.kind == GameState.EventKind.MUDIK:
			match s.zones[g.to].kind:
				GameState.ZoneKind.KANTOR, GameState.ZoneKind.SEKOLAH:
					faktor *= Balance.MUDIK_WORK_TRIPS
				GameState.ZoneKind.PASAR:
					faktor *= Balance.MUDIK_MARKET_TRIPS
	return faktor


## Benar jika trayek bus atau kereta dengan halte ini akan memicu demo sopir angkot.
static func triggers_demo(s: GameState, mode: int, stops: PackedInt32Array) -> bool:
	if mode == GameState.Mode.ANGKOT:
		return false
	for line: GameState.Line in s.lines:
		if line.mode != GameState.Mode.ANGKOT:
			continue
		var terlayani: int = 0
		for halte: int in line.stops:
			for baru: int in stops:
				if Transit.distance(halte, baru) <= Balance.DEMO_STOP_DISTANCE:
					terlayani += 1
					break
		if terlayani >= Balance.DEMO_STOP_SHARE * line.stops.size():
			return true
	return false


static func _berlaku(s: GameState, e: GameState.Event) -> bool:
	return e.start_day <= s.day and s.day < e.end_day


static func _random_destination(s: GameState) -> int:
	var tujuan: Array[GameState.Zone] = s.zones.filter(
			func(z: GameState.Zone) -> bool: return z.kind != GameState.ZoneKind.RUMAH)
	return tujuan[int(Rng.next(s) * tujuan.size())].id
