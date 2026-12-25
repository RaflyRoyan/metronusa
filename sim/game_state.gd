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
	var riders: int
	var income: int
	var cost: int


class Group:
	var from: int = -1
	var to: int = -1
	var trips: float
	var share: float
	var motor_cost: float = -1.0
	var transit_cost: float = -1.0
	var lines: PackedInt32Array
	var motor_path: PackedInt32Array


class Event:
	var kind: EventKind
	var start_day: int
	## Hari pertama kejadian sudah tidak berlaku.
	var end_day: int
	var tiles: PackedInt32Array
	var zone: int = -1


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
var avg_speed: float
var negative_days: int
var jam_days: int
var result: Result = Result.MAIN
