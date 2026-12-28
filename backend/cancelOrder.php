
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

    if (!$orderId || $orderId < 1) {
        fail($pdo, 400, 'Invalid order ID');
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

    // Validate customer session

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

    $user = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$user) {
        fail($pdo, 401, 'Invalid or expired session');
    }

    if ($user['role'] !== 'customer') {
        fail($pdo, 403, 'Customer access required');
    }

    $userId = (int)$user['id'];

    $pdo->beginTransaction();

    // Lock customer

    $stmt = $pdo->prepare(
        "SELECT id FROM users
         WHERE id = :id
         AND role = 'customer'
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $userId
    ]);

    if (!$stmt->fetch()) {
        fail($pdo, 403, 'Customer access required');
    }

    // Verify order ownership

    $stmt = $pdo->prepare(
        "SELECT
            id,
            branch_id,
            pickup_slot_id,
            return_due_at,
            returned_at,
            status
         FROM orders
         WHERE id = :order_id
         AND user_id = :user_id
         FOR UPDATE"
    );

    $stmt->execute([
        'order_id' => $orderId,
        'user_id' => $userId
    ]);

    $order = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$order) {
        fail($pdo, 404, 'Order not found');
    }

    if ($order['status'] !== 'Pending') {

        fail(
            $pdo,
            409,
            'Only pending orders can be cancelled'
        );
    }

    $branchId = (int)$order['branch_id'];
    $slotId = (int)$order['pickup_slot_id'];

    if ($branchId < 1 || $slotId < 1) {

        fail(
            $pdo,
            409,
            'Order has no pickup reservation'
        );
    }

    // Lock branch

    $stmt = $pdo->prepare(
        "SELECT id
         FROM branches
         WHERE id = :id
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $branchId
    ]);

    if (!$stmt->fetch()) {
        fail($pdo, 409, 'Branch not found');
    }

    // Validate pickup slot

    $stmt = $pdo->prepare(
        "SELECT id, reserved_count
         FROM pickup_slots
         WHERE id = :id
         AND branch_id = :branch_id
         AND starts_at > UTC_TIMESTAMP()
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $slotId,
        'branch_id' => $branchId
    ]);

    $slot = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$slot) {

        fail(
            $pdo,
            409,
            'Pickup time has already started or is unavailable'
        );
    }

    if ((int)$slot['reserved_count'] < 1) {
        fail($pdo, 409, 'Invalid reservation count');
    }

    // Retrieve order items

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
        fail($pdo, 409, 'Order contains no products');
    }

    $stockRestored = 0;
    $equipmentReleased = 0;

    // Restore only consumable products

    $restore = $pdo->prepare(
        "UPDATE branch_stock
         SET quantity = quantity + :quantity
         WHERE branch_id = :branch_id
         AND menu_id = :menu_id"
    );

    foreach ($items as $item) {

        $quantity = (int)$item['quantity'];

        if (!$item['menu_id'] || $quantity < 1) {

            fail($pdo, 409, 'Invalid order item');
        }

        if ((int)$item['is_returnable'] === 1) {

            // Equipment stock was not deducted

            $equipmentReleased += $quantity;

            continue;
        }

        $restore->execute([
            'quantity' => $quantity,
            'branch_id' => $branchId,
            'menu_id' => (int)$item['menu_id']
        ]);

        if ($restore->rowCount() !== 1) {

            fail(
                $pdo,
                409,
                'Stock restoration failed'
            );
        }

        $stockRestored += $quantity;
    }

    // Release pickup capacity

    $stmt = $pdo->prepare(
        "UPDATE pickup_slots
         SET reserved_count = reserved_count - 1
         WHERE id = :id
         AND reserved_count > 0
         AND starts_at > UTC_TIMESTAMP()"
    );

    $stmt->execute([
        'id' => $slotId
    ]);

    if ($stmt->rowCount() !== 1) {

        fail(
            $pdo,
            409,
            'Reservation restoration failed'
        );
    }

    // Cancel order and release equipment reservation

    $stmt = $pdo->prepare(
        "UPDATE orders
         SET status = 'Cancelled'
         WHERE id = :id
         AND status = 'Pending'"
    );

    $stmt->execute([
        'id' => $orderId
    ]);

    if ($stmt->rowCount() !== 1) {

        fail(
            $pdo,
            409,
            'Order status update failed'
        );
    }

    $pdo->commit();

    respond(200, [
        'success' => true,
        'message' => 'Order cancelled successfully',
        'order_id' => $orderId,
        'status' => 'Cancelled',
        'stock_restored' => $stockRestored > 0,
        'restored_quantity' => $stockRestored,
        'equipment_released' => $equipmentReleased,
        'pickup_slot_released' => true
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Order cancellation failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to cancel order'
    ]);
}
