class_name Balance extends RefCounted
## Semua angka keseimbangan permainan.

const MAP_SIZE := 32
## Ukuran awal zona, diurutkan sesuai GameState.ZoneKind (rumah, kantor, pasar, sekolah).
const ZONE_SIZE: Array[float] = [100.0, 160.0, 120.0, 90.0]
## Rata-rata pertumbuhan tiap zona per bulan.
const GROWTH_PER_MONTH := 0.006
## Bagian acak pertumbuhan: tiap zona tumbuh (nilai ini + acak [0, 1)) kali rata-rata.
const GROWTH_SPREAD_MIN := 0.5

## Menit per petak di jalan kosong. AStar2D menganggap bobot motor tidak pernah di bawah 1.
const MOTOR_MINUTES := 1.0
## Diurutkan sesuai GameState.Mode (angkot, bus, kereta).
const MODE_MINUTES: Array[float] = [1.25, 1.1, 0.6]
## Beban per petak per periode sebelum jalan terasa macet.
const ROAD_CAPACITY := 200.0
## Sisa kapasitas motor dan angkot di petak berjalur khusus.
const BUS_LANE_CAPACITY := 0.6
## Menit = dasar * (1 + FACTOR * (beban / kapasitas) ^ POWER), paling banyak MAX_SLOWDOWN kali dasar.
const CONGESTION_FACTOR := 0.15
const CONGESTION_POWER := 4.0
const MAX_SLOWDOWN := 20.0
