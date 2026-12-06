
<?php
require_once 'config.php';

header('Content-Type: application/json');
header('Access-Control-Allow-Origin: http://localhost:3001');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    exit;
}

$pdo = database();

function simpanFoto($base64) {
    if (!$base64) return null;

    $base64 = preg_replace('/^data:image\/\w+;base64,/', '', $base64);
    $data = base64_decode($base64, true);

    if ($data === false) return null;

    $folder = __DIR__ . '/uploads/';

    if (!is_dir($folder)) {
        mkdir($folder, 0777, true);
    }

    $nama = 'foto_' . bin2hex(random_bytes(8)) . '.jpg';
    file_put_contents($folder . $nama, $data);

    return 'http://127.0.0.1:8000/uploads/' . $nama;
}

$method = $_SERVER['REQUEST_METHOD'];
$data = json_decode(file_get_contents('php://input'), true) ?? [];

try {
    if ($method === 'GET') {
        $stmt = $pdo->query("SELECT * FROM mahasiswa ORDER BY id DESC");
        echo json_encode($stmt->fetchAll(PDO::FETCH_ASSOC));
    }

    elseif ($method === 'POST') {
        $foto = simpanFoto($data['foto_base64'] ?? null)
            ?? ($data['foto_url'] ?? '');

        $stmt = $pdo->prepare(
            "INSERT INTO mahasiswa
            (nim, nama, prodi, fakultas, angkatan, foto_url, profil)
            VALUES (?, ?, ?, ?, ?, ?, ?)"
        );

        $stmt->execute([
            $data['nim'], $data['nama'], $data['prodi'],
            $data['fakultas'], $data['angkatan'],
            $foto, $data['profil']
        ]);

        echo json_encode(['message' => 'Berhasil menambahkan mahasiswa']);
    }

    elseif ($method === 'PUT') {
        $foto = simpanFoto($data['foto_base64'] ?? null)
            ?? ($data['foto_url'] ?? '');

        $stmt = $pdo->prepare(
            "UPDATE mahasiswa SET
            nim=?, nama=?, prodi=?, fakultas=?,
            angkatan=?, foto_url=?, profil=?
            WHERE id=?"
        );

        $stmt->execute([
            $data['nim'], $data['nama'], $data['prodi'],
            $data['fakultas'], $data['angkatan'],
            $foto, $data['profil'], $data['id']
        ]);

        echo json_encode(['message' => 'Berhasil mengubah mahasiswa']);
    }

    elseif ($method === 'DELETE') {
        $stmt = $pdo->prepare("DELETE FROM mahasiswa WHERE id=?");
        $stmt->execute([$data['id']]);

        echo json_encode(['message' => 'Berhasil menghapus mahasiswa']);
    }

} catch (Throwable $e) {
    http_response_code(500);
    echo json_encode(['error' => $e->getMessage()]);
}
