
<?php
require_once __DIR__ . '/cors.php';
header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function respond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    respond(405, [
        'success' => false,
        'message' => 'POST method required'
    ]);
}

try {

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    $token = $data['token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        respond(401, [
            'success' => false,
            'message' => 'Invalid session token'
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
        "SELECT users.id, users.role
         FROM users
         INNER JOIN sessions
         ON users.id = sessions.user_id
         WHERE sessions.token = :token
         AND sessions.expires_at > NOW()"
    );

    $stmt->execute([
        'token' => hash('sha256', $token)
    ]);

    $staff = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$staff) {
        respond(401, [
            'success' => false,
            'message' => 'Invalid or expired session'
        ]);
    }

    if ($staff['role'] !== 'staff') {
        respond(403, [
            'success' => false,
            'message' => 'Staff access required'
        ]);
    }

    $branchId = filter_var(
        $data['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$branchId || $branchId < 1) {
        respond(400, [
            'success' => false,
            'message' => 'Invalid branch ID'
        ]);
    }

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
            menu.id AS menu_id,
            menu.name,
            menu.description,
            menu.price,
            menu.image,
            menu.category,
            menu.is_returnable,
            COALESCE(branch_stock.quantity, 0)
                AS quantity,
            branch_stock.updated_at
         FROM menu
         INNER JOIN branch_stock
         ON branch_stock.menu_id = menu.id
         AND branch_stock.branch_id = :branch_id
         ORDER BY menu.id ASC"
    );

    $stmt->execute([
        'branch_id' => $branchId
    ]);

    $stock = $stmt->fetchAll(PDO::FETCH_ASSOC);

    respond(200, [
        'success' => true,
        'message' => 'Stock retrieved successfully',
        'branch' => $branch,
        'total' => count($stock),
        'stock' => $stock
    ]);

} catch (Throwable $e) {

    error_log('Staff get stock request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve stock'
    ]);
}
