CREATE DATABASE IF NOT EXISTS praktikum_mobile
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE praktikum_mobile;
CREATE TABLE IF NOT EXISTS barang (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  kode VARCHAR(30) NOT NULL UNIQUE,
  nama VARCHAR(120) NOT NULL,
  stok INT NOT NULL DEFAULT 0,
  CONSTRAINT chk_stok_nonnegatif CHECK (stok >= 0)
) ENGINE=InnoDB;
INSERT INTO barang (kode, nama, stok)
VALUES ('B001', 'Laptop', 5), ('B002', 'Mouse', 10)
ON DUPLICATE KEY UPDATE kode = VALUES(kode);
