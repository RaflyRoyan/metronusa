class_name Balance extends RefCounted
## Semua angka keseimbangan permainan.

const MAP_SIZE := 32
## Ukuran awal zona, diurutkan sesuai GameState.ZoneKind (rumah, kantor, pasar, sekolah).
const ZONE_SIZE: Array[float] = [100.0, 160.0, 120.0, 90.0]
## Rata-rata pertumbuhan tiap zona per bulan.
const GROWTH_PER_MONTH := 0.013
## Bagian acak pertumbuhan: tiap zona tumbuh (nilai ini + acak [0, 1)) kali rata-rata.
const GROWTH_SPREAD_MIN := 0.5

## Menit per petak di jalan kosong. AStar2D menganggap bobot motor tidak pernah di bawah 1.
const MOTOR_MINUTES := 1.0
## Diurutkan sesuai GameState.Mode (angkot, bus, kereta). Bus paling lambat karena sering
## berhenti, tetapi di jalur khusus lamanya tidak pernah bertambah.
const MODE_MINUTES: Array[float] = [1.3, 2.4, 0.4]
## Beban per petak per periode sebelum jalan terasa macet.
const ROAD_CAPACITY := 1100.0
## Sisa kapasitas motor dan angkot di petak berjalur khusus.
const BUS_LANE_CAPACITY := 0.9
## Menit = dasar * (1 + FACTOR * (beban / kapasitas) ^ POWER), paling banyak MAX_SLOWDOWN kali dasar.
const CONGESTION_FACTOR := 0.15
const CONGESTION_POWER := 2.5
const MAX_SLOWDOWN := 20.0

## Jarak jalan kaki dihitung Manhattan, dalam petak.
const WALK_MINUTES := 2.5
## Jarak jalan kaki terjauh dari zona ke halte, dan antarhalte saat transit.
const MAX_STOP_WALK := 4
const MAX_TRANSFER_WALK := 2
const MAX_TRANSFERS := 2
## Menit tambahan yang dirasakan tiap kali transit.
const TRANSFER_PENALTY := 7.0
## Nilai satu menit dalam rupiah, untuk mengubah tarif menjadi waktu.
const RUPIAH_PER_MINUTE := 500.0

## Kas awal, dalam rupiah.
const START_CASH := 30_000_000_000

## Harga dan tarif diurutkan sesuai GameState.Mode (angkot, bus, kereta).
const STOP_PRICE: Array[int] = [5_000_000, 50_000_000, 4_000_000_000]
const VEHICLE_PRICE: Array[int] = [150_000_000, 500_000_000, 14_000_000_000]
const DEFAULT_FARE: Array[int] = [5000, 5000, 10_000]
## Harga rel kereta per petak.
const RAIL_PRICE_PER_TILE := 2_500_000_000
## Harga jalur khusus bus per petak.
const BUS_LANE_PRICE := 100_000_000

## Batas per trayek. Koridor yang masih penuh bisa ditambah trayek lain, jadi yang menahan bus
## adalah lamanya perjalanan (MODE_MINUTES), dan yang menahan kereta adalah harganya.
const MAX_FLEET := 10
const MAX_FARE := 20_000
## Persen harga kendaraan yang kembali saat armada dijual.
const VEHICLE_REFUND_PERCENT := 50

## Kelompok warga paling banyak. Tiap zona rumah mendapat jatah yang sama ke tujuan terdekat.
const MAX_GROUPS := 120
## Perjalanan harian per satuan ukuran zona rumah.
const TRIPS_PER_SIZE := 78.0
## Jarak (petak) yang membuat daya tarik sebuah tujuan tinggal setengah.
const DISTANCE_DECAY := 18.0
## Bagian perjalanan harian per periode: pagi sibuk, siang, sore sibuk, malam.
const PERIOD_SHARE: Array[float] = [0.265, 0.235, 0.265, 0.235]
## Lama satu periode, untuk menghitung berapa kali kendaraan lewat.
const PERIOD_MINUTES := 120.0

## Bensin motor per petak dan parkir per perjalanan, dalam rupiah.
const FUEL_PER_TILE := 200
const PARKING_FEE := 7000
## Menit selisih biaya yang membuat warga condong kuat ke pilihan yang lebih murah.
const CHOICE_SCALE := 9.0
## Bagian jarak ke target yang ditempuh porsi angkutan umum tiap langkah.
const SHARE_ADJUST := 0.2
## Jumlah giliran: tiap langkah hanya 1/REFRESH_SLOTS kelompok yang menghitung ulang rute.
const REFRESH_SLOTS := 4

## Penumpang per kendaraan dan beban jalan tiap kali lewat (setara motor), diurutkan sesuai
## GameState.Mode (angkot, bus, kereta).
const VEHICLE_CAPACITY: Array[int] = [16, 35, 450]
const VEHICLE_ROAD_USE: Array[float] = [3.0, 6.0, 0.0]
## Biaya operasional per kendaraan per hari, diurutkan sesuai GameState.Mode.
const VEHICLE_DAILY_COST: Array[int] = [300_000, 1_400_000, 10_000_000]
## Perawatan rel kereta per petak per hari.
const RAIL_UPKEEP_PER_TILE := 3_000_000
const MONTHLY_SUBSIDY := 250_000_000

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

## Banjir dan konser acak tidak muncul sebelum hari ke sekian.
const EVENT_GRACE_DAYS := 30
## Bulan musim hujan, peluang banjir per hari di bulan itu, dan lamanya.
const FLOOD_MONTHS: Array[int] = [11, 12, 1, 2]
const FLOOD_CHANCE := 0.03
const FLOOD_DAYS := 3
## Peluang konser per hari, lamanya, dan pengali perjalanan ke zona konser.
const CONCERT_CHANCE := 0.02
const CONCERT_DAYS := 1
const CONCERT_TRIPS := 4.0
## Mudik dimulai tanggal 1 bulan ini tiap tahun.
const MUDIK_MONTH := 4
const MUDIK_DAYS := 7
## Pengali perjalanan saat mudik: ke kantor dan sekolah, lalu ke pasar.
const MUDIK_WORK_TRIPS := 0.3
const MUDIK_MARKET_TRIPS := 2.0
## Demo sopir angkot dipicu trayek baru yang melayani sekian bagian halte sebuah angkot.
## Halte angkot terlayani jika ada halte baru dalam jarak DEMO_STOP_DISTANCE petak.
const DEMO_DAYS := 3
const DEMO_STOP_SHARE := 0.5
const DEMO_STOP_DISTANCE := 2
