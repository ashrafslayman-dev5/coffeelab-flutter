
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

    $branchId = filter_var(
        $_GET['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$branchId || $branchId < 1) {
        respond(400, [
            'success' => false,
            'message' => 'Invalid branch ID'
        ]);
    }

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

    $stmt = $pdo->prepare(
        "SELECT id, name, location
         FROM branches
         WHERE id = :id
         AND is_active = 1"
    );

    $stmt->execute([
        'id' => $branchId
    ]);

    $branch = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$branch) {
        respond(404, [
            'success' => false,
            'message' => 'Branch not found'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT
            id,
            starts_at,
            ends_at,
            capacity,
            reserved_count
         FROM pickup_slots
         WHERE branch_id = :branch_id
         AND is_active = 1
         AND starts_at > UTC_TIMESTAMP()
         ORDER BY starts_at ASC"
    );

    $stmt->execute([
        'branch_id' => $branchId
    ]);

    $slots = $stmt->fetchAll(PDO::FETCH_ASSOC);

    foreach ($slots as &$slot) {

        $slot['id'] = (int)$slot['id'];

        $slot['capacity'] =
            (int)$slot['capacity'];

        $slot['reserved_count'] =
            (int)$slot['reserved_count'];

        $slot['remaining'] = max(
            0,
            $slot['capacity'] -
            $slot['reserved_count']
        );

        $slot['available'] =
            $slot['remaining'] > 0;

        $slot['starts_at'] =
            str_replace(' ', 'T', $slot['starts_at']) . 'Z';

        $slot['ends_at'] =
            str_replace(' ', 'T', $slot['ends_at']) . 'Z';
    }

    unset($slot);

    respond(200, [
        'success' => true,
        'message' => 'Pickup slots retrieved successfully',
        'branch' => $branch,
        'total' => count($slots),
        'slots' => $slots
    ]);

} catch (Throwable $e) {

    error_log('Get pickup slots request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve pickup slots'
    ]);
}
