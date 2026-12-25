class_name Game extends RefCounted
## Permainan baru.


## Permainan lengkap yang siap dimainkan. Seed yang sama menghasilkan state yang sama.
static func create(game_seed: int) -> GameState:
	var s := GameState.new()
	# State pengacak hanya 32 bit.
	s.rng = game_seed & 0xFFFFFFFF
	CityMap.create(s)
	s.cash = Balance.START_CASH
	s.day = 0
	s.period = 0
	s.avg_speed = 1.0
	s.next_line_id = 1
	s.result = GameState.Result.MAIN
	Demand.build_groups(s)
	return s


## Memajukan satu periode. Diam jika permainan sudah berakhir.
static func step(s: GameState) -> void:
	if s.result != GameState.Result.MAIN:
		return
	Demand.assign(s)
	s.speed_today += s.avg_speed
	s.period += 1
	if s.period == Balance.PERIODS_PER_DAY:
		s.period = 0
		end_day(s)


## Menutup satu hari: kas, riwayat porsi angkutan umum, hal bulanan, lalu menang atau kalah.
static func end_day(s: GameState) -> void:
	if s.result != GameState.Result.MAIN:
		return
	s.share_history.append(s.transit_trips_today / s.trips_today if s.trips_today > 0.0 else 0.0)
	if s.share_history.size() > Balance.HISTORY_DAYS:
		s.share_history.remove_at(0)
	for line: GameState.Line in s.lines:
		line.riders = line.riders_today
		line.income = line.income_today
		line.cost = line.fleet * Balance.VEHICLE_DAILY_COST[line.mode]
		if line.mode == GameState.Mode.KERETA:
			line.cost += line.path.size() * Balance.RAIL_UPKEEP_PER_TILE
		s.cash += line.income - line.cost
		line.riders_today = 0
		line.income_today = 0
	# speed_today 0 berarti tidak ada periode yang berjalan, karena kecepatan selalu positif.
	var kecepatan: float = s.speed_today / Balance.PERIODS_PER_DAY if s.speed_today > 0.0 \
			else s.avg_speed
	s.transit_trips_today = 0.0
	s.trips_today = 0.0
	s.speed_today = 0.0
	s.day += 1
	if s.day % Balance.DAYS_PER_MONTH == 0:
		s.cash += Balance.MONTHLY_SUBSIDY
		CityMap.grow(s)
		Demand.build_groups(s)

	s.negative_days = s.negative_days + 1 if s.cash < 0 else 0
	s.jam_days = s.jam_days + 1 if kecepatan < Balance.JAM_SPEED else 0
	# Menang didahulukan jika terjadi di hari yang sama dengan kalah.
	if s.share_history.size() == Balance.HISTORY_DAYS \
			and Demand.share(s) >= Balance.WIN_SHARE - 0.000001:
		s.result = GameState.Result.MENANG
	elif s.negative_days >= Balance.BANKRUPT_DAYS:
		s.result = GameState.Result.KAS_HABIS
	elif s.jam_days >= Balance.JAM_DAYS:
		s.result = GameState.Result.MACET_TOTAL
	elif s.day >= Balance.MAX_DAYS:
		s.result = GameState.Result.WAKTU_HABIS
