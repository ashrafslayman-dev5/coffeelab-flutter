
<?php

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
            'message' => 'Invalid session'
        ]);
    }

    $orderId = filter_var(
        $data['order_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$orderId || $orderId < 1) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid order ID'
        ]);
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
         JOIN users
         ON users.id = sessions.user_id
         WHERE sessions.token = :token
         AND sessions.expires_at > NOW()"
    );

    $stmt->execute([
        'token' => hash('sha256', $token)
    ]);

    $user = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$user) {

        respond(401, [
            'success' => false,
            'message' => 'Invalid or expired session'
        ]);
    }

    if ($user['role'] !== 'customer') {

        respond(403, [
            'success' => false,
            'message' => 'Customer access required'
        ]);
    }

    // Retrieve order and verify ownership

    $stmt = $pdo->prepare(
        "SELECT
            orders.id,
            orders.id AS order_id,
            orders.total,
            orders.status,
            orders.created_at,
            orders.branch_id,
            branches.name AS branch,
            branches.location,
            orders.pickup_slot_id,
            pickup_slots.starts_at,
            pickup_slots.ends_at, DATE_FORMAT(     orders.return_due_at,     '%Y-%m-%dT%H:%i:%sZ' ) AS return_due_at, DATE_FORMAT(     orders.returned_at,     '%Y-%m-%dT%H:%i:%sZ' ) AS returned_at, (orders.return_due_at IS NOT NULL)     AS is_equipment_loan
         FROM orders
         LEFT JOIN branches
         ON branches.id = orders.branch_id
         LEFT JOIN pickup_slots
         ON pickup_slots.id = orders.pickup_slot_id
         WHERE orders.id = :order_id
         AND orders.user_id = :user_id"
    );

    $stmt->execute([
        'order_id' => $orderId,
        'user_id' => $user['id']
    ]);

    $order = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$order) {

        respond(404, [
            'success' => false,
            'message' => 'Order not found'
        ]);
    }

    // Retrieve ordered products

    $stmt = $pdo->prepare(
        "SELECT
            order_items.id,
            order_items.menu_id,
            order_items.name,
            order_items.size,
            order_items.quantity,
            order_items.unit_price,
            order_items.subtotal,
            menu.image
         FROM order_items
         LEFT JOIN menu
         ON menu.id = order_items.menu_id
         WHERE order_items.order_id = :order_id
         ORDER BY order_items.id ASC"
    );

    $stmt->execute([
        'order_id' => $orderId
    ]);

    $items = $stmt->fetchAll(PDO::FETCH_ASSOC);

    $order['id'] = (int)$order['id'];
    $order['order_id'] = (int)$order['order_id'];

    $order['can_cancel'] = false;

    if ($order['starts_at'] !== null) {

        $start = new DateTimeImmutable(
            $order['starts_at'],
            new DateTimeZone('UTC')
        );

        $now = new DateTimeImmutable(
            'now',
            new DateTimeZone('UTC')
        );

        $order['can_cancel'] =
            $order['status'] === 'Pending'
            && $start > $now
            && $order['branch_id'] !== null;

        $order['starts_at'] =
            $start->format('Y-m-d\TH:i:s\Z');
    }

    if ($order['ends_at'] !== null) {

        $order['ends_at'] = str_replace(
            ' ', 'T', $order['ends_at']
        ) . 'Z';
    }

    $order['items'] = $items;

    respond(200, [
        'success' => true,
        'message' => 'Order details retrieved successfully',
        'order' => $order,
        'items' => $items
    ]);

} catch (Throwable $e) {

    error_log('Order details retrieval failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve order details'
    ]);
}
