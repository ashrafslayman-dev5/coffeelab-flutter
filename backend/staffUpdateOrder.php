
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

    $orderId = filter_var(
        $data['order_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $newStatus = $data['status'] ?? '';

    $allowedStatuses = [
        'Confirmed',
        'Preparing',
        'Ready',
        'Collected'
    ];

    if (!$orderId ||
        $orderId < 1 ||
        !in_array($newStatus, $allowedStatuses, true)) {

        fail($pdo, 400, 'Invalid order information');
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
         JOIN users ON users.id = sessions.user_id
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

    // Find order reference

    $stmt = $pdo->prepare(
        "SELECT id, user_id, branch_id
         FROM orders
         WHERE id = :id"
    );

    $stmt->execute(['id' => $orderId]);

    $reference = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$reference) {
        fail($pdo, 404, 'Order not found');
    }

    $pdo->beginTransaction();

    // Lock customer

    $stmt = $pdo->prepare(
        "SELECT id FROM users
         WHERE id = :id
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $reference['user_id']
    ]);

    if (!$stmt->fetch()) {
        fail($pdo, 404, 'Customer not found');
    }

    // Lock branch

    if ($reference['branch_id'] !== null) {

        $stmt = $pdo->prepare(
            "SELECT id FROM branches
             WHERE id = :id
             FOR UPDATE"
        );

        $stmt->execute([
            'id' => $reference['branch_id']
        ]);

        if (!$stmt->fetch()) {
            fail($pdo, 404, 'Branch not found');
        }
    }

    // Lock order

    $stmt = $pdo->prepare(
        "SELECT *
         FROM orders
         WHERE id = :id
         FOR UPDATE"
    );

    $stmt->execute(['id' => $orderId]);

    $order = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$order) {
        fail($pdo, 404, 'Order not found');
    }

    $currentStatus = $order['status'];

    // Validate status transitions

    $transitions = [
        'Pending' => ['Confirmed'],
        'Confirmed' => ['Preparing'],
        'Preparing' => ['Ready'],
        'Ready' => ['Collected'],
        'Collected' => [],
        'Cancelled' => [],
        'Returned' => []
    ];

    $allowed = $transitions[$currentStatus] ?? [];

    if (!in_array($newStatus, $allowed, true)) {

        fail(
            $pdo,
            409,
            'Invalid status transition from ' .
            $currentStatus . ' to ' . $newStatus
        );
    }

    $isEquipmentLoan =
        $order['return_due_at'] !== null;

    // Protect physical equipment collection

    if ($newStatus === 'Collected' &&
        $isEquipmentLoan) {

        $stmt = $pdo->prepare(
            "SELECT starts_at, ends_at
             FROM pickup_slots
             WHERE id = :id
             AND branch_id = :branch_id
             FOR UPDATE"
        );

        $stmt->execute([
            'id' => $order['pickup_slot_id'],
            'branch_id' => $order['branch_id']
        ]);

        $slot = $stmt->fetch(PDO::FETCH_ASSOC);

        if (!$slot) {
            fail($pdo, 409, 'Invalid pickup reservation');
        }

        $now = $pdo->query(
            "SELECT UTC_TIMESTAMP()"
        )->fetchColumn();

        // Prevent early or expired collection

        if ($now < $slot['starts_at']) {

            fail(
                $pdo,
                409,
                'Equipment pickup time has not started'
            );
        }

        if ($now >= $order['return_due_at']) {

            fail(
                $pdo,
                409,
                'Equipment loan period has expired'
            );
        }

        // Retrieve required equipment quantities

        $stmt = $pdo->prepare(
            "SELECT menu_id, quantity, is_returnable
             FROM order_items
             WHERE order_id = :order_id
             ORDER BY menu_id
             FOR UPDATE"
        );

        $stmt->execute([
            'order_id' => $orderId
        ]);

        $items = $stmt->fetchAll(PDO::FETCH_ASSOC);

        if (empty($items)) {
            fail($pdo, 409, 'No equipment found');
        }

        $required = [];

        foreach ($items as $item) {

            $menuId = (int)$item['menu_id'];
            $quantity = (int)$item['quantity'];

            if ((int)$item['is_returnable'] !== 1 ||
                $menuId < 1 ||
                $quantity < 1) {

                fail($pdo, 409, 'Invalid equipment item');
            }

            $required[$menuId] =
                ($required[$menuId] ?? 0) + $quantity;
        }

        ksort($required);

        foreach ($required as $menuId => $quantity) {

            // Read total physical inventory

            $stmt = $pdo->prepare(
                "SELECT quantity
                 FROM branch_stock
                 WHERE branch_id = :branch_id
                 AND menu_id = :menu_id
                 FOR UPDATE"
            );

            $stmt->execute([
                'branch_id' => $order['branch_id'],
                'menu_id' => $menuId
            ]);

            $totalStock = (int)$stmt->fetchColumn();

            // Count collected and unreturned units

            $stmt = $pdo->prepare(
                "SELECT oi.quantity
                 FROM order_items oi
                 JOIN orders o
                 ON o.id = oi.order_id
                 WHERE o.branch_id = :branch_id
                 AND oi.menu_id = :menu_id
                 AND oi.is_returnable = 1
                 AND o.status = 'Collected'
                 AND o.returned_at IS NULL
                 FOR UPDATE"
            );

            $stmt->execute([
                'branch_id' => $order['branch_id'],
                'menu_id' => $menuId
            ]);

            $borrowed = 0;

            foreach ($stmt->fetchAll(PDO::FETCH_COLUMN)
                     as $units) {

                $borrowed += (int)$units;
            }

            $physicalAvailable = max(
                0,
                $totalStock - $borrowed
            );

            if ($physicalAvailable < $quantity) {

                fail(
                    $pdo,
                    409,
                    'Insufficient physical equipment inventory'
                );
            }
        }
    }

    // Update order status

    $stmt = $pdo->prepare(
        "UPDATE orders
         SET status = :new_status
         WHERE id = :id
         AND status = :current_status"
    );

    $stmt->execute([
        'new_status' => $newStatus,
        'id' => $orderId,
        'current_status' => $currentStatus
    ]);

    if ($stmt->rowCount() !== 1) {
        fail($pdo, 409, 'Order status update failed');
    }

    $pdo->commit();

    respond(200, [
        'success' => true,
        'message' => 'Order status updated successfully',
        'order_id' => $orderId,
        'previous_status' => $currentStatus,
        'status' => $newStatus,
        'is_equipment_loan' => $isEquipmentLoan
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Staff order update failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to update order status'
    ]);
}
