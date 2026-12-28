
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

        fail(
            $pdo,
            401,
            'Invalid or expired session'
        );
    }

    if ($staff['role'] !== 'staff') {

        fail($pdo, 403, 'Staff access required');
    }

    // Find the order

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

    if (!$reference['branch_id']) {
        fail($pdo, 409, 'Order has no branch');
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

    // Lock and validate order

    $stmt = $pdo->prepare(
        "SELECT
            id,
            status,
            return_due_at,
            returned_at
         FROM orders
         WHERE id = :id
         AND user_id = :user_id
         AND branch_id = :branch_id
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $orderId,
        'user_id' => $reference['user_id'],
        'branch_id' => $reference['branch_id']
    ]);

    $order = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$order) {
        fail($pdo, 404, 'Order not found');
    }

    if ($order['return_due_at'] === null) {

        fail(
            $pdo,
            409,
            'This order is not an equipment loan'
        );
    }

    if ($order['status'] === 'Returned' ||
        $order['returned_at'] !== null) {

        fail(
            $pdo,
            409,
            'Equipment has already been returned'
        );
    }

    if ($order['status'] !== 'Collected') {

        fail(
            $pdo,
            409,
            'Only collected equipment can be returned'
        );
    }

    // Retrieve returnable equipment

    $stmt = $pdo->prepare(
        "SELECT menu_id, quantity, is_returnable
         FROM order_items
         WHERE order_id = :order_id
         FOR UPDATE"
    );

    $stmt->execute([
        'order_id' => $orderId
    ]);

    $items = $stmt->fetchAll(PDO::FETCH_ASSOC);

    if (empty($items)) {

        fail(
            $pdo,
            409,
            'No equipment found in this order'
        );
    }

    $returnedQuantity = 0;

    foreach ($items as $item) {

        if ((int)$item['is_returnable'] !== 1 ||
            !$item['menu_id'] ||
            (int)$item['quantity'] < 1) {

            fail(
                $pdo,
                409,
                'Invalid equipment item'
            );
        }

        $returnedQuantity +=
            (int)$item['quantity'];
    }

    // Record return time

    $now = new DateTimeImmutable(
        'now',
        new DateTimeZone('UTC')
    );

    $returnedAt = $now->format(
        'Y-m-d H:i:s'
    );

    $dueDate = new DateTimeImmutable(
        $order['return_due_at'],
        new DateTimeZone('UTC')
    );

    $isLate = $now > $dueDate;

    // Complete equipment return

    $stmt = $pdo->prepare(
        "UPDATE orders
         SET status = 'Returned',
             returned_at = :returned_at
         WHERE id = :id
         AND status = 'Collected'
         AND returned_at IS NULL"
    );

    $stmt->execute([
        'returned_at' => $returnedAt,
        'id' => $orderId
    ]);

    if ($stmt->rowCount() !== 1) {

        fail(
            $pdo,
            409,
            'Equipment return failed'
        );
    }

    $pdo->commit();

    respond(200, [
        'success' => true,
        'message' => 'Equipment returned successfully',
        'order_id' => $orderId,
        'status' => 'Returned',
        'returned_quantity' => $returnedQuantity,
        'returned_at' =>
            $now->format('Y-m-d\TH:i:s\Z'),
        'return_due_at' =>
            $dueDate->format('Y-m-d\TH:i:s\Z'),
        'late_return' => $isLate
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Equipment return failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to return equipment'
    ]);
}
