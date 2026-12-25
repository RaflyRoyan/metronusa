class_name Rng extends RefCounted
## Pengacak mulberry32. State-nya 32 bit supaya aman disimpan di JSON.


## Memajukan s.rng dan mengembalikan nilai dalam rentang [0, 1).
static func next(s: GameState) -> float:
	s.rng = (s.rng + 0x6D2B79F5) & 0xFFFFFFFF
	var t: int = s.rng
	t = ((t ^ (t >> 15)) * (t | 1)) & 0xFFFFFFFF
	t ^= (t + (t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF
	return (t ^ (t >> 14)) / 4294967296.0
