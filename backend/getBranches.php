
<?php
require_once __DIR__ . '/cors.php';
header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function respond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {

    respond(405, [
        'success' => false,
        'message' => 'GET method required'
    ]);
}

try {

    $host = getenv('DB_HOST');
    $port = getenv('DB_PORT');
    $dbname = getenv('DB_NAME');
    $username = getenv('DB_USERNAME');
    $password = getenv('DB_PASSWORD');

    $dsn = "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4";

    $pdo = new PDO(
        $dsn, $username, $password
    );

    $pdo->setAttribute(
        PDO::ATTR_ERRMODE,
        PDO::ERRMODE_EXCEPTION
    );

    $stmt = $pdo->query(
        "SELECT
            id,
            name,
            location
         FROM branches
         WHERE is_active = 1
         ORDER BY id ASC"
    );

    $branches = $stmt->fetchAll(
        PDO::FETCH_ASSOC
    );

    respond(200, [
        'success' => true,
        'message' => 'Branches retrieved successfully',
        'total' => count($branches),
        'branches' => $branches
    ]);

} catch (Throwable $e) {

    error_log('Get branches request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve branches'
    ]);
}
