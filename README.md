# Praktikum 12A: PHP Native + MySQL REST API

1. Siapkan PHP 8.1+ dengan `pdo_mysql`, MySQL/MariaDB, VS Code.
2. Jalankan isi `database.sql` pada MySQL/phpMyAdmin.
3. Pastikan kredensial pada `config.php` sesuai environment lokal (`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASS`).
4. Jalankan `php -S 127.0.0.1:8000` dari folder `backend/`.
5. Buka `http://127.0.0.1:8000/barang.php` dan uji metode HTTP.
6. Untuk pembelajaran bertahap, **salin isi** `tahap/Tahap_N_barang.php` ke `backend/barang.php` (jangan ubah `config.php`).
7. Hanya gunakan server lokal untuk pengembangan. Jangan mengekspos kredensial database atau server PHP development ke internet.
