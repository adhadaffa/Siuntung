# SiUntung — Flutter MVP

Aplikasi kasir dan pengelolaan usaha UMKM berdasarkan rancangan SiUntung.

## Status

Versi ini adalah **MVP demo lokal** untuk menguji alur utama. Data disimpan pada perangkat melalui `shared_preferences`. Belum ada sinkronisasi antargawai, backend online, akun produksi, atau pencadangan ke cloud.

## Fitur yang tersedia

- Login demo dengan pilihan peran Pemilik, Kasir, dan Admin.
- Dashboard omzet, jumlah transaksi, pengeluaran, saldo kas, dan peringatan stok minimum.
- Kasir dengan keranjang, metode Tunai/QRIS/Transfer, total, dan kembalian.
- Produk dan stok: tambah produk, stok masuk, dan hapus produk.
- Pencatatan kas masuk dan pengeluaran.
- Ringkasan penjualan, HPP, laba kotor, laba bersih, dan saldo kas.
- Salin ringkasan sebagai teks CSV untuk Excel/Google Sheets.

## Akun demo

| Peran | Username | Password |
|---|---|---|
| Kasir | `kasir01` | `demo1234` |
| Pemilik | `pemilik01` | `demo1234` |
| Admin | `admin01` | `demo1234` |

Akun ini hanya untuk demonstrasi. Jangan gunakan untuk produksi.

## Build APK otomatis

Workflow ada di `.github/workflows/build-apk.yml` dan berjalan saat ada push ke `main` atau dapat dijalankan manual dari tab **Actions**.

1. Buka tab **Actions** pada repository.
2. Pilih **Build SiUntung APK**.
3. Tunggu sampai job berstatus **Success**.
4. Buka run yang berhasil.
5. Pada bagian **Artifacts**, unduh `siuntung-android-apk`.
6. Ekstrak ZIP, lalu instal `app-release.apk` pada perangkat Android.

## Catatan sebelum produksi

- Repository sebaiknya diubah menjadi **Private** sebelum menambahkan konfigurasi bisnis yang sensitif.
- Login demo saat ini bukan autentikasi aman: username dan password demo ditanam di aplikasi.
- Data lokal hanya ada pada perangkat yang menjalankan aplikasi; tidak otomatis dibagikan dengan perangkat kasir lain.
- QRIS dan transfer hanya dicatat sebagai metode pembayaran, bukan terhubung ke payment gateway.
- Ekspor PDF/Excel penuh, backup/pemulihan, server backend, sinkronisasi multi-perangkat, dan kontrol hak akses produksi belum diselesaikan.
- Sebelum dipakai untuk transaksi nyata, diperlukan backend aman, autentikasi produksi, aturan akses per peran, backup, dan pengujian UAT.

## Teknologi

- Flutter / Dart
- `shared_preferences` untuk penyimpanan lokal MVP
- `intl` untuk format tanggal dan rupiah
- GitHub Actions untuk build APK Android
