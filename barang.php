<?php
declare(strict_types=1);
require_once __DIR__ . '/config.php';

// Khusus pengembangan lokal Flutter Web pada port 3000.
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';

if (
    $origin === 'http://localhost:3000' ||
    $origin === 'http://127.0.0.1:3000' ||
    $origin === 'http://localhost:3001' ||
    $origin === 'http://127.0.0.1:3001'
) {
    header('Access-Control-Allow-Origin: ' . $origin);
    header('Vary: Origin');
}

header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');
header('Content-Type: application/json; charset=utf-8');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function jawab(int $status, mixed $data = null): never {
    http_response_code($status);
    if ($status !== 204) echo json_encode($data, JSON_UNESCAPED_UNICODE);
    exit;
}
function bodyJson(): array {
    $raw = file_get_contents('php://input');
    try { $data = json_decode($raw, true, 512, JSON_THROW_ON_ERROR); }
    catch (JsonException $e) { jawab(400, ['error' => 'JSON tidak valid']); }
    if (!is_array($data) || array_is_list($data)) {
        jawab(400, ['error' => 'Body harus berupa objek JSON']);
    }
    return $data;
}
function validasi(array $data, bool $lengkap): array {
    $izin = ['kode', 'nama', 'stok'];
    foreach (array_keys($data) as $key) {
        if (!in_array($key, $izin, true)) jawab(422, ['error' => 'Atribut tidak dikenal: ' . $key]);
    }
    if ($lengkap) {
        foreach ($izin as $key) {
            if (!array_key_exists($key, $data)) jawab(422, ['error' => "Atribut {$key} wajib diisi"]);
        }
    }
    if (!$lengkap && !$data) jawab(422, ['error' => 'Isi setidaknya satu atribut']);
    foreach (['kode', 'nama'] as $key) {
        if (array_key_exists($key, $data)) {
            if (!is_string($data[$key]) || trim($data[$key]) === '') {
                jawab(422, ['error' => "{$key} harus berupa teks yang tidak kosong"]);
            }
            $data[$key] = trim($data[$key]);
            if ($key === 'kode') $data[$key] = strtoupper($data[$key]);
            if (strlen($data[$key]) > ($key === 'kode' ? 30 : 120)) {
                jawab(422, ['error' => "{$key} terlalu panjang"]);
            }
        }
    }
    if (array_key_exists('stok', $data) && (!is_int($data['stok']) || $data['stok'] < 0)) {
        jawab(422, ['error' => 'stok harus bilangan bulat >= 0']);
    }
    return $data;
}

$method = $_SERVER['REQUEST_METHOD'];
$idRaw = $_GET['id'] ?? null;
if ($idRaw !== null && (!ctype_digit((string)$idRaw) || (int)$idRaw < 1)) {
    jawab(400, ['error' => 'id harus bilangan bulat positif']);
}
$id = $idRaw === null ? null : (int)$idRaw;
try {
    $pdo = database();
    if ($method === 'GET') {
        if ($id === null) {
            $rows = $pdo->query('SELECT id, kode, nama, stok FROM barang ORDER BY id DESC')->fetchAll();
            jawab(200, $rows);
        }
        $stmt = $pdo->prepare('SELECT id, kode, nama, stok FROM barang WHERE id = ?');
        $stmt->execute([$id]);
        $row = $stmt->fetch();
        if (!$row) jawab(404, ['error' => 'Barang tidak ditemukan']);
        jawab(200, $row);
    }
    if ($method === 'POST') {
        if ($id !== null) jawab(400, ['error' => 'POST tidak menggunakan id']);
        $d = validasi(bodyJson(), true);
        $stmt = $pdo->prepare('INSERT INTO barang (kode, nama, stok) VALUES (?, ?, ?)');
        $stmt->execute([$d['kode'], $d['nama'], $d['stok']]);
        jawab(201, ['id' => (int)$pdo->lastInsertId(), ...$d]);
    }
    if ($method === 'PUT') {
        if ($id === null) jawab(400, ['error' => 'PUT membutuhkan id']);
        $d = validasi(bodyJson(), true);
        $stmt = $pdo->prepare('UPDATE barang SET kode=?, nama=?, stok=? WHERE id=?');
        $stmt->execute([$d['kode'], $d['nama'], $d['stok'], $id]);
        $check = $pdo->prepare('SELECT id, kode, nama, stok FROM barang WHERE id=?');
        $check->execute([$id]);
        $row = $check->fetch();
        if (!$row) jawab(404, ['error' => 'Barang tidak ditemukan']);
        jawab(200, $row);
    }
    if ($method === 'PATCH') {
        if ($id === null) jawab(400, ['error' => 'PATCH membutuhkan id']);
        $d = validasi(bodyJson(), false);
        // Nama kolom hanya berasal dari daftar izin validasi.
        $set = implode(', ', array_map(fn($k) => "{$k} = ?", array_keys($d)));
        $stmt = $pdo->prepare("UPDATE barang SET {$set} WHERE id = ?");
        $stmt->execute([...array_values($d), $id]);
        $check = $pdo->prepare('SELECT id, kode, nama, stok FROM barang WHERE id=?');
        $check->execute([$id]);
        $row = $check->fetch();
        if (!$row) jawab(404, ['error' => 'Barang tidak ditemukan']);
        jawab(200, $row);
    }
    if ($method === 'DELETE') {
        if ($id === null) jawab(400, ['error' => 'DELETE membutuhkan id']);
        $stmt = $pdo->prepare('DELETE FROM barang WHERE id=?');
        $stmt->execute([$id]);
        if ($stmt->rowCount() === 0) jawab(404, ['error' => 'Barang tidak ditemukan']);
        jawab(204);
    }
    jawab(405, ['error' => 'Method tidak didukung']);
} catch (PDOException $e) {
    if (($e->errorInfo[1] ?? null) === 1062) {
        jawab(409, ['error' => 'Kode barang sudah digunakan']);
    }
    error_log($e->getMessage());
    jawab(500, ['error' => 'Gangguan database pada server']);
}
