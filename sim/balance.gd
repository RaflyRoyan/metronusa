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

## Jarak jalan kaki dihitung Manhattan, dalam petak.
const WALK_MINUTES := 3.0
## Jarak jalan kaki terjauh dari zona ke halte, dan antarhalte saat transit.
const MAX_STOP_WALK := 4
const MAX_TRANSFER_WALK := 2
const MAX_TRANSFERS := 2
## Menit tambahan yang dirasakan tiap kali transit.
const TRANSFER_PENALTY := 8.0
## Nilai satu menit dalam rupiah, untuk mengubah tarif menjadi waktu.
const RUPIAH_PER_MINUTE := 500.0

## Kas awal, dalam rupiah.
const START_CASH := 20_000_000_000

## Harga dan tarif diurutkan sesuai GameState.Mode (angkot, bus, kereta).
const STOP_PRICE: Array[int] = [5_000_000, 25_000_000, 1_000_000_000]
const VEHICLE_PRICE: Array[int] = [150_000_000, 600_000_000, 8_000_000_000]
const DEFAULT_FARE: Array[int] = [4000, 3500, 6000]
## Harga rel kereta per petak.
const RAIL_PRICE_PER_TILE := 500_000_000
## Harga jalur khusus bus per petak.
const BUS_LANE_PRICE := 100_000_000

const MAX_FLEET := 50
const MAX_FARE := 50_000
## Persen harga kendaraan yang kembali saat armada dijual.
const VEHICLE_REFUND_PERCENT := 50

## Kelompok warga paling banyak. Tiap zona rumah mendapat jatah yang sama ke tujuan terdekat.
const MAX_GROUPS := 120
## Perjalanan harian per satuan ukuran zona rumah.
const TRIPS_PER_SIZE := 6.0
## Jarak (petak) yang membuat daya tarik sebuah tujuan tinggal setengah.
const DISTANCE_DECAY := 8.0
## Bagian perjalanan harian per periode: pagi sibuk, siang, sore sibuk, malam.
const PERIOD_SHARE: Array[float] = [0.35, 0.15, 0.35, 0.15]
## Lama satu periode, untuk menghitung berapa kali kendaraan lewat.
const PERIOD_MINUTES := 120.0

## Bensin motor per petak dan parkir per perjalanan, dalam rupiah.
const FUEL_PER_TILE := 500
const PARKING_FEE := 5000
## Menit selisih biaya yang membuat warga condong kuat ke pilihan yang lebih murah.
const CHOICE_SCALE := 8.0
## Bagian jarak ke target yang ditempuh porsi angkutan umum tiap langkah.
const SHARE_ADJUST := 0.2
## Jumlah giliran: tiap langkah hanya 1/REFRESH_SLOTS kelompok yang menghitung ulang rute.
const REFRESH_SLOTS := 4

## Penumpang per kendaraan dan beban jalan tiap kali lewat (setara motor), diurutkan sesuai
## GameState.Mode (angkot, bus, kereta).
const VEHICLE_CAPACITY: Array[int] = [10, 40, 300]
const VEHICLE_ROAD_USE: Array[float] = [1.5, 3.0, 0.0]
## Biaya operasional per kendaraan per hari, diurutkan sesuai GameState.Mode.
const VEHICLE_DAILY_COST: Array[int] = [300_000, 1_200_000, 15_000_000]
## Perawatan rel kereta per petak per hari.
const RAIL_UPKEEP_PER_TILE := 500_000
const MONTHLY_SUBSIDY := 1_000_000_000

const DAYS_PER_MONTH := 30
const PERIODS_PER_DAY := 4

## Menang jika rata-rata porsi angkutan umum selama HISTORY_DAYS hari mencapai WIN_SHARE.
const WIN_SHARE := 0.6
const HISTORY_DAYS := 30
## Kalah jika kas negatif, atau kecepatan harian di bawah JAM_SPEED, sekian hari berturut-turut.
const BANKRUPT_DAYS := 30
const JAM_SPEED := 0.15
const JAM_DAYS := 30
const MAX_DAYS := 3600
