class_name Balance extends RefCounted
## Semua angka keseimbangan permainan.

const MAP_SIZE := 32
## Ukuran awal zona, diurutkan sesuai GameState.ZoneKind (rumah, kantor, pasar, sekolah).
const ZONE_SIZE: Array[float] = [100.0, 160.0, 120.0, 90.0]
## Rata-rata pertumbuhan tiap zona per bulan.
const GROWTH_PER_MONTH := 0.006
