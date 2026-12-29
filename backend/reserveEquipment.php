
<?php

require_once __DIR__ . '/cors.php';

header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

define('COFFEELAB_INTERNAL', true);

require_once __DIR__ . '/getLoanAvailability.php';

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

    // Database connection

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

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    if (!is_array($data)) {
        fail($pdo, 400, 'Invalid JSON request');
    }

    // Validate session token

    $token = $data['token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        fail($pdo, 401, 'Invalid session');
    }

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

    // Validate reservation details

    $branchId = filter_var(
        $data['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $slotId = filter_var(
        $data['pickup_slot_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$branchId || $branchId < 1 ||
        !$slotId || $slotId < 1) {

        fail($pdo, 400, 'Select branch and pickup time');
    }

    $menuId = filter_var(
        $data['menu_id'] ?? null,
        FILTER_VALIDATE_INT,
        [
            'options' => [
                'min_range' => 1,
                'max_range' => 2147483647
            ]
        ]
    );

    $quantity = filter_var(
        $data['quantity'] ?? null,
        FILTER_VALIDATE_INT,
        [
            'options' => [
                'min_range' => 1,
                'max_range' => 2147483647
            ]
        ]
    );

    if ($menuId === false || $quantity === false) {
        fail(
            $pdo,
            400,
            'Valid equipment ID and quantity required'
        );
    }

    // Begin database transaction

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

    // Validate and lock branch

    $stmt = $pdo->prepare(
        "SELECT id, name FROM branches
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

    // Validate pickup slot

    $stmt = $pdo->prepare(
        "SELECT *
         FROM pickup_slots
         WHERE id = :slot_id
         AND branch_id = :branch_id
         AND is_active = 1
         AND starts_at > UTC_TIMESTAMP()
         FOR UPDATE"
    );

    $stmt->execute([
        'slot_id' => $slotId,
        'branch_id' => $branchId
    ]);

    $slot = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$slot) {
        fail($pdo, 404, 'Pickup slot unavailable');
    }

    if ((int)$slot['reserved_count'] >=
        (int)$slot['capacity']) {

        fail($pdo, 409, 'Pickup slot is fully booked');
    }

    // Retrieve selected returnable equipment

    $stmt = $pdo->prepare(
        "SELECT id, name, price
         FROM menu
         WHERE id = :menu_id
         AND is_returnable = 1
         FOR UPDATE"
    );

    $stmt->execute([
        'menu_id' => $menuId
    ]);

    $item = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$item) {
        fail($pdo, 404, 'Returnable equipment not found');
    }

    // Validate return date and time

    $returnDate = parseLoanDate(
        $data['return_due_at'] ?? null
    );

    if (!$returnDate) {
        fail($pdo, 400, 'Valid return time required');
    }

    $returnDueAt = $returnDate->format(
        'Y-m-d H:i:s'
    );

    if ($returnDueAt <= $slot['ends_at']) {
        fail(
            $pdo,
            400,
            'Return time must be after pickup window'
        );
    }

    $requestedEnd = $returnDueAt;

    // Prevent overlapping customer reservations

    $stmt = $pdo->prepare(
        "SELECT o.id
         FROM orders o
         JOIN pickup_slots ps
         ON ps.id = o.pickup_slot_id
         WHERE o.user_id = :user_id

         AND (
            o.status IN (
                'Pending',
                'Confirmed',
                'Preparing',
                'Ready'
            )
            OR (
                o.status = 'Collected'
                AND o.return_due_at IS NOT NULL
                AND o.returned_at IS NULL
            )
         )

         AND (ps.starts_at < :requested_end OR o.status = 'Collected')

         AND (
            COALESCE(
                o.return_due_at,
                ps.ends_at
            ) > :requested_start

            OR (
                o.status = 'Collected'
                AND o.return_due_at <= UTC_TIMESTAMP()
                AND o.returned_at IS NULL
            )
         )

         LIMIT 1
         FOR UPDATE"
    );

    $stmt->execute([
        'user_id' => $userId,
        'requested_start' => $slot['starts_at'],
        'requested_end' => $requestedEnd
    ]);

    if ($stmt->fetch()) {

        fail(
            $pdo,
            409,
            'You already have a conflicting pickup reservation'
        );
    }

    // Check laboratory capacity across the full loan interval.
    // The branch row is already locked inside this transaction.
    if (labAvailableAllocations(
        $pdo, $branchId, $slot['starts_at'], $returnDueAt, true
    ) < 1) {
        fail($pdo, 409, 'Laboratory capacity reached for the requested loan period');
    }

    // Verify equipment availability

    $available = loanAvailableUnits(
        $pdo,
        $branchId,
        $menuId,
        $slot['starts_at'],
        $returnDueAt,
        true
    );

    if ($available < $quantity) {

        fail(
            $pdo,
            409,
            'Insufficient equipment availability for ' .
            $item['name']
        );
    }

    // Calculate reservation total

    $priceCents = (int)round(
        (float)$item['price'] * 100
    );

    $totalCents = $priceCents * $quantity;

    if ($priceCents < 0 ||
        $totalCents > 9999999999) {

        fail($pdo, 400, 'Invalid reservation total');
    }

    $unitPrice = number_format(
        $priceCents / 100,
        2,
        '.',
        ''
    );

    $total = number_format(
        $totalCents / 100,
        2,
        '.',
        ''
    );

    // Reserve pickup capacity

    $stmt = $pdo->prepare(
        "UPDATE pickup_slots
         SET reserved_count = reserved_count + 1
         WHERE id = :id
         AND is_active = 1
         AND starts_at > UTC_TIMESTAMP()
         AND reserved_count < capacity"
    );

    $stmt->execute([
        'id' => $slotId
    ]);

    if ($stmt->rowCount() !== 1) {
        fail($pdo, 409, 'Pickup slot unavailable');
    }

    // Create equipment reservation

    $stmt = $pdo->prepare(
        "INSERT INTO orders
         (
            user_id,
            branch_id,
            pickup_slot_id,
            return_due_at,
            total,
            status
         )
         VALUES
         (
            :user_id,
            :branch_id,
            :pickup_slot_id,
            :return_due_at,
            :total,
            'Pending'
         )"
    );

    $stmt->execute([
        'user_id' => $userId,
        'branch_id' => $branchId,
        'pickup_slot_id' => $slotId,
        'return_due_at' => $returnDueAt,
        'total' => $total
    ]);

    $orderId = (int)$pdo->lastInsertId();

    // Save reservation equipment

    $stmt = $pdo->prepare(
        "INSERT INTO order_items
         (
            order_id,
            menu_id,
            name,
            size,
            quantity,
            unit_price,
            subtotal,
            is_returnable
         )
         VALUES
         (
            :order_id,
            :menu_id,
            :name,
            :size,
            :quantity,
            :unit_price,
            :subtotal,
            :is_returnable
         )"
    );

    $stmt->execute([
        'order_id' => $orderId,
        'menu_id' => $menuId,
        'name' => $item['name'],
        'size' => 'Standard',
        'quantity' => $quantity,
        'unit_price' => $unitPrice,
        'subtotal' => $total,
        'is_returnable' => 1
    ]);

    // Commit reservation

    $pdo->commit();

    respond(200, [

        'success' => true,

        'message' =>
            'Equipment reservation created successfully',

        'order_id' => $orderId,

        'order_type' => 'equipment_loan',

        'menu_id' => $menuId,

        'quantity' => $quantity,

        'branch_id' => $branchId,

        'branch' => $branch['name'],

        'pickup_slot_id' => $slotId,

        'starts_at' => str_replace(
            ' ',
            'T',
            $slot['starts_at']
        ) . 'Z',

        'ends_at' => str_replace(
            ' ',
            'T',
            $slot['ends_at']
        ) . 'Z',

        'return_due_at' => str_replace(
            ' ',
            'T',
            $returnDueAt
        ) . 'Z',

        'total' => $total,

        'status' => 'Pending'
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log(
        'Reservation failed: ' . $e->getCode()
    );

    respond(500, [
        'success' => false,
        'message' => 'Reservation failed'
    ]);
}
