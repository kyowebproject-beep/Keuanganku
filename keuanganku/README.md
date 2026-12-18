# Keuanganku

Pencatatan keuangan pribadi offline (Flutter + SQLite): dashboard, riwayat dan filter,
kategori, grafik, ekspor CSV/Excel, dan pengingat akhir bulan.

## Kebutuhan
Flutter 3.38.1 atau lebih baru, Java 17, Android SDK.

## Menjalankan
    flutter create --platforms=android --org com.example --project-name keuanganku .
    flutter pub get
    flutter run

## Build APK
    flutter build apk --release

Hasil: build/app/outputs/flutter-apk/app-release.apk

Catatan: konfigurasi bawaan menandatangani release dengan kunci debug.
Untuk distribusi resmi, buat keystore sendiri.

## Fitur
- Dashboard, riwayat + filter, kategori, grafik laporan
- Budget bulanan: gaji dibagi per kategori dalam persen, dengan progres di dashboard
- Mode gelap hitam-biru (menu titik tiga di dashboard)
- Ekspor CSV dan Excel, pengingat akhir bulan

## Build lewat GitHub Actions
Push ke branch `main`, lalu ambil APK di tab Actions, bagian Artifacts.
