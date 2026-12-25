class_name GameState extends RefCounted
## Seluruh data satu permainan. Biaya yang tidak tersedia bernilai -1.0,
## zona yang tidak ada bernilai -1.

enum Mode { ANGKOT, BUS, KERETA }
enum ZoneKind { RUMAH, KANTOR, PASAR, SEKOLAH }
enum Result { MAIN, MENANG, KAS_HABIS, MACET_TOTAL, WAKTU_HABIS }
enum EventKind { BANJIR, KONSER, MUDIK, DEMO }


class Zone:
	var id: int
	var tile: int
	var kind: ZoneKind
	var size: float


class Line:
	var id: int
	var mode: Mode
	var stops: PackedInt32Array
	var path: PackedInt32Array
	var fleet: int
	var fare: int
	var opened_day: int
	## riders, income, dan cost milik hari terakhir yang sudah selesai.
	var riders: int
	var income: int
	## Hitungan hari yang sedang berjalan.
	var riders_today: int
	var income_today: int
	var cost: int


class Group:
	var from: int = -1
	var to: int = -1
	var trips: float
	var share: float
	var motor_cost: float = -1.0
	var transit_cost: float = -1.0
	## Jumlah tarif yang dipakai saat transit_cost dihitung.
	var fare: int
	var lines: PackedInt32Array
	var motor_path: PackedInt32Array
	## Bagian peminat angkutan umum yang terangkut pada periode terakhir. Di bawah 1 berarti
	## kendaraan penuh.
	var carried: float = 1.0


class Event:
	var kind: EventKind
	var start_day: int
	## Hari pertama kejadian sudah tidak berlaku.
	var end_day: int
	var tiles: PackedInt32Array
	var zone: int = -1

	func berlaku(day: int) -> bool:
		return start_day <= day and day < end_day


var rng: int
var day: int
var period: int
var cash: int
var road: PackedByteArray
var low: PackedByteArray
var bus_lane: PackedByteArray
var zones: Array[Zone]
var lines: Array[Line]
var next_line_id: int
var groups: Array[Group]
var road_load: PackedFloat64Array
var events: Array[Event]
## Maksimal 30 hari.
var share_history: PackedFloat64Array
## Kecepatan periode terakhir.
var avg_speed: float
## Hitungan hari yang sedang berjalan: perjalanan naik angkutan umum, semua perjalanan, dan
## jumlah kecepatan tiap periode.
var transit_trips_today: float
var trips_today: float
var speed_today: float
var negative_days: int
var jam_days: int
var result: Result = Result.MAIN
