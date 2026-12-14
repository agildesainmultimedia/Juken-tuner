# Juken Tuner – iOS + ESP32 Bridge

Aplikasi iPhone untuk ECU BRT Juken 5+ Racing Turbo, lewat bridge ESP32.

```
iPhone ⇄ (BLE + PIN) ⇄ ESP32 ⇄ (Bluetooth Classic + PIN) ⇄ Kabel Bluetooth BRT ⇄ ECU
```

Versi 0.1 **hanya membaca**: live data, rekam CSV, baca 4 map (Base/Fuel/Injector/Ignition), simpan backup JSON. Tidak ada perintah tulis ke ECU.

## Isi folder

```
esp32/JukenBridge/JukenBridge.ino   program ESP32
ios/project.yml                     definisi project Xcode (dibuat otomatis oleh XcodeGen)
ios/JukenTuner/*.swift              source aplikasi iOS
.github/workflows/build-ios.yml     build otomatis jadi file .ipa di GitHub
```

---

## Bagian A – Program ESP32 (dari Windows)

### A1. Siapkan Arduino IDE
1. Install **Arduino IDE 2** dari arduino.cc.
2. File → Preferences → *Additional boards manager URLs*, isi:
   `https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json`
3. Tools → Board → Boards Manager → cari **esp32 by Espressif Systems** → pilih versi **2.0.17** → Install.
   Versi ini penting, kode ditulis dan dicek untuk 2.0.17.
4. Colok ESP32 ke laptop. Kalau tidak muncul di Tools → Port, install driver **CP210x** atau **CH340** (lihat tulisan chip kecil dekat port USB ESP32).

### A2. Isi pengaturan di bagian atas `JukenBridge.ino`

| Nama | Isi dengan |
|---|---|
| `JUKEN_BT_NAME` | Nama Bluetooth kabel BRT persis seperti yang muncul saat di-scan di HP |
| `JUKEN_BT_PIN` | PIN yang tertera di modul kabel BRT |
| `BRIDGE_PASSKEY` | 6 digit angka buatanmu sendiri (ganti dari 123456). Ini PIN iPhone → ESP32 |
| `JUKEN_BT_ADDRESS` | Boleh kosong. Isi alamat MAC kabel (format `AA:BB:CC:DD:EE:FF`) kalau koneksi pakai nama gagal |

### A3. Upload
1. Tools → Board → **ESP32 Dev Module**.
2. Tools → Partition Scheme → **Huge APP (3MB No OTA/1MB SPIFFS)**. Wajib, karena program memakai Bluetooth Classic + BLE sekaligus.
3. Klik Upload. Kalau macet di "Connecting...", tahan tombol **BOOT** di ESP32 sampai upload mulai.

### A4. Arti lampu biru ESP32
| Lampu | Artinya |
|---|---|
| Kedip cepat | Belum tersambung ke ECU (kontak OFF, atau nama/PIN salah) |
| Kedip lambat | Tersambung ke ECU, iPhone belum terhubung |
| Nyala terus | ECU dan iPhone dua-duanya terhubung |

Catatan: kabel BRT hanya bisa dipakai satu perangkat. Kalau HP Android sedang terhubung ke kabel, ESP32 tidak bisa masuk, begitu pula sebaliknya.

---

## Bagian B – Build aplikasi iOS (tanpa Mac)

1. Buat akun di github.com → **New repository**.
   - **Public**: menit build macOS gratis tanpa batas.
   - **Private**: kuota gratis 2000 menit/bulan, tapi menit macOS dihitung 10×, jadi kira-kira 20–30 kali build.
2. Di repo baru: **Add file → Upload files** → seret isi folder `JukenTuner` (folder `esp32`, `ios`, `.github`, dan `README.md`) → Commit.
   Pastikan folder `.github/workflows` ikut terupload.
3. Buka tab **Actions** → "Build iOS IPA" berjalan otomatis (bisa juga dijalankan manual lewat *Run workflow*). Tunggu sekitar 5–10 menit.
4. Kalau hijau: klik run tersebut → bagian **Artifacts** → download `JukenTuner-ipa` (zip) → extract → dapat `JukenTuner.ipa`.
   Kalau merah: buka langkah "Build app", copy baris yang mengandung `error:`, lalu kirim ke Claude.

## Bagian C – Install ke iPhone dengan Sideloadly

1. Install **iTunes** dan **iCloud** versi dari website Apple (bukan versi Microsoft Store), lalu **Sideloadly** dari sideloadly.io.
2. Colok iPhone pakai kabel, pilih "Trust" di iPhone.
3. Seret `JukenTuner.ipa` ke Sideloadly → isi Apple ID → Start.
4. Di iPhone:
   - Settings → Privacy & Security → **Developer Mode** → ON (iPhone akan restart).
   - Settings → General → **VPN & Device Management** → percayai Apple ID kamu.
5. Dengan Apple ID gratis, app harus **di-sign ulang tiap 7 hari**: ulangi langkah 3. Data di dalam app (backup, log) tetap aman selama kamu menginstall ulang di atas app yang sama.
   Supaya aman, kirim file backup ke iCloud Drive atau laptop secara berkala (tab File → tombol share).

---

## Cara pakai pertama kali

1. Kontak motor ON → tunggu lampu ESP32 kedip lambat.
2. App → tab **Koneksi** → Cari bridge → pilih **JukenBridge** → masukkan `BRIDGE_PASSKEY` saat iPhone meminta kode.
3. Status "ECU Juken: Terhubung" dan identitas ECU muncul.
4. Tab **Map** → **Baca semua map + simpan backup**. Lakukan ini dulu sebelum hal lain, supaya kamu punya backup map asli.
5. Tab **Live** → Mulai, untuk melihat data real-time. Tombol Rekam menyimpan CSV.
6. Tab **Konsol** menampilkan semua komunikasi mentah. Berguna untuk mencocokkan protokol dengan rekaman aplikasi resmi.

## Yang masih harus diverifikasi

- Protokol diambil dari proyek open-source untuk Juken 5 Racing Turbo. Kecocokannya dengan Juken 5+ milikmu dicek dari rekaman Bluetooth HCI snoop log aplikasi resmi di HP Android.
- Sumbu RPM kolom map belum diketahui, jadi kolom masih diberi label C0, C1, dst.
- Format perintah TULIS map belum pernah terekam dari aplikasi asli, jadi fitur tulis belum dibuka.
