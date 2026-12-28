
<?php
require_once __DIR__ . '/cors.php';
header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function respond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

function fail($pdo, $status, $message) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    respond($status, [
        'success' => false,
        'message' => $message
    ]);
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    respond(405, [
        'success' => false,
        'message' => 'POST method required'
    ]);
}

$pdo = null;

try {

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    $token = $data['token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        fail($pdo, 401, 'Invalid session');
    }

    $host = getenv('DB_HOST');
    $port = getenv('DB_PORT');
    $dbname = getenv('DB_NAME');
    $username = getenv('DB_USERNAME');
    $password = getenv('DB_PASSWORD');

    $dsn = "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4";

    $pdo = new PDO($dsn, $username, $password);

    $pdo->setAttribute(
        PDO::ATTR_ERRMODE,
        PDO::ERRMODE_EXCEPTION
    );

    // Validate staff session

    $stmt = $pdo->prepare(
        "SELECT users.id, users.role
         FROM sessions
         JOIN users
         ON users.id = sessions.user_id
         WHERE sessions.token = :token
         AND sessions.expires_at > NOW()"
    );

    $stmt->execute([
        'token' => hash('sha256', $token)
    ]);

    $staff = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$staff) {
        fail($pdo, 401, 'Invalid or expired session');
    }

    if ($staff['role'] !== 'staff') {
        fail($pdo, 403, 'Staff access required');
    }

    $branchId = filter_var(
        $data['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $menuId = filter_var(
        $data['menu_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $quantity = filter_var(
        $data['quantity'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$branchId ||
        $branchId < 1 ||
        !$menuId ||
        $menuId < 1 ||
        !isset($data['quantity']) ||
        is_bool($data['quantity']) ||
        $quantity === false ||
        $quantity < 0 ||
        $quantity > 100000) {

        fail($pdo, 400, 'Invalid stock information');
    }

    $pdo->beginTransaction();

    // Lock branch

    $stmt = $pdo->prepare(
        "SELECT id, name
         FROM branches
         WHERE id = :id
         AND is_active = 1
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $branchId
    ]);

    $branch = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$branch) {
        fail($pdo, 404, 'Branch not found');
    }

    // Lock product

    $stmt = $pdo->prepare(
        "SELECT id, name, is_returnable
         FROM menu
         WHERE id = :id
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $menuId
    ]);

    $product = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$product) {
        fail($pdo, 404, 'Product not found');
    }

    $isReturnable =
        (int)$product['is_returnable'] === 1;

    $minimumStock = 0;

    // Protect existing equipment loans

    if ($isReturnable) {

        $now = $pdo->query(
            "SELECT UTC_TIMESTAMP()"
        )->fetchColumn();

        $stmt = $pdo->prepare(
            "SELECT
                oi.quantity,
                ps.starts_at,
                o.return_due_at,
                o.status
             FROM orders o
             JOIN order_items oi
                ON oi.order_id = o.id
             JOIN pickup_slots ps
                ON ps.id = o.pickup_slot_id
             WHERE o.branch_id = :branch_id
             AND oi.menu_id = :menu_id
             AND oi.is_returnable = 1
             AND o.return_due_at IS NOT NULL
             AND o.returned_at IS NULL
             AND o.status IN (
                'Pending',
                'Confirmed',
                'Preparing',
                'Ready',
                'Collected'
             )
             FOR UPDATE"
        );

        $stmt->execute([
            'branch_id' => $branchId,
            'menu_id' => $menuId
        ]);

        $loans = $stmt->fetchAll(
            PDO::FETCH_ASSOC
        );

        $events = [];

        foreach ($loans as $loan) {

            $start = max(
                $now,
                $loan['starts_at']
            );

            $end = $loan['return_due_at'];

            if ($loan['status'] === 'Collected') {

                $start = $now;

                // Protect overdue, unreturned equipment

                if ($end <= $now) {
                    $end = '9999-12-31 23:59:59';
                }
            }

            if ($end <= $start) {
                continue;
            }

            $units = (int)$loan['quantity'];

            $events[$start] =
                ($events[$start] ?? 0) + $units;

            $events[$end] =
                ($events[$end] ?? 0) - $units;
        }

        ksort($events);

        $reserved = 0;

        foreach ($events as $change) {

            $reserved += $change;

            $minimumStock = max(
                $minimumStock,
                $reserved
            );
        }

        if ($quantity < $minimumStock) {

            $pdo->rollBack();

            respond(409, [
                'success' => false,
                'message' =>
                    'Stock reduction conflicts with existing equipment loans',
                'minimum_required_stock' =>
                    $minimumStock,
                'requested_quantity' =>
                    $quantity
            ]);
        }
    }

    // Save stock

    $stmt = $pdo->prepare(
        "INSERT INTO branch_stock
         (branch_id, menu_id, quantity)
         VALUES
         (:branch_id, :menu_id, :quantity)
         ON DUPLICATE KEY UPDATE
         quantity = :new_quantity"
    );

    $stmt->execute([
        'branch_id' => $branchId,
        'menu_id' => $menuId,
        'quantity' => $quantity,
        'new_quantity' => $quantity
    ]);

    $pdo->commit();

    respond(200, [
        'success' => true,
        'message' => 'Stock updated successfully',
        'branch_id' => $branchId,
        'branch' => $branch['name'],
        'menu_id' => $menuId,
        'product' => $product['name'],
        'is_returnable' => $isReturnable,
        'quantity' => $quantity,
        'minimum_required_stock' => $minimumStock
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Staff stock update failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to update stock'
    ]);
}
