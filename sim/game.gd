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
	return s
