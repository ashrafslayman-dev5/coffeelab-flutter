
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

    $token = $data['token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        fail($pdo, 401, 'Invalid session');
    }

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

    $pdo->beginTransaction();

    // Lock customer

    $stmt = $pdo->prepare(
        "SELECT id FROM users
         WHERE id = :id
         AND role = 'customer'
         FOR UPDATE"
    );

    $stmt->execute(['id' => $userId]);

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

    $stmt->execute(['id' => $branchId]);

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

    // Retrieve cart

    $stmt = $pdo->prepare(
        "SELECT
            cart.id AS cart_id,
            cart.menu_id,
            cart.size,
            cart.quantity,
            menu.name,
            menu.price,
            menu.is_returnable
         FROM cart
         JOIN menu ON cart.menu_id = menu.id
         WHERE cart.user_id = :user_id
         ORDER BY cart.menu_id, cart.id
         FOR UPDATE"
    );

    $stmt->execute(['user_id' => $userId]);

    $cart = $stmt->fetchAll(PDO::FETCH_ASSOC);

    if (empty($cart)) {
        fail($pdo, 400, 'Your cart is empty');
    }

    // Determine order type

    $hasEquipment = false;
    $hasCoffee = false;

    foreach ($cart as $item) {

        if ((int)$item['is_returnable'] === 1) {
            $hasEquipment = true;
        } else {
            $hasCoffee = true;
        }
    }

    if ($hasEquipment && $hasCoffee) {

        fail(
            $pdo,
            400,
            'Place coffee orders and equipment loans separately'
        );
    }

    $returnDueAt = null;
    $requestedEnd = $slot['ends_at'];

    // Validate equipment return time

    if ($hasEquipment) {

        $returnDate = parseLoanDate(
            $data['return_due_at'] ?? null
        );

        if (!$returnDate) {

            fail(
                $pdo,
                400,
                'Valid return time required'
            );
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
    }

    // Detect overlapping customer reservations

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

         AND ps.starts_at < :requested_end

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

    // Calculate prices and required quantities

    $totalCents = 0;
    $requiredStock = [];

    foreach ($cart as &$item) {

        $menuId = (int)$item['menu_id'];
        $quantity = (int)$item['quantity'];

        if ($quantity < 1) {
            fail($pdo, 400, 'Invalid quantity');
        }

        $priceCents = (int)round(
            (float)$item['price'] * 100
        );

        if (!$hasEquipment) {

            if ($item['size'] === 'Medium') {
                $priceCents += 100;
            } elseif ($item['size'] === 'Large') {
                $priceCents += 200;
            }
        }

        $subtotalCents = $priceCents * $quantity;

        $item['unit_price'] = number_format(
            $priceCents / 100, 2, '.', ''
        );

        $item['subtotal'] = number_format(
            $subtotalCents / 100, 2, '.', ''
        );

        $totalCents += $subtotalCents;

        if (!isset($requiredStock[$menuId])) {

            $requiredStock[$menuId] = [
                'name' => $item['name'],
                'quantity' => 0
            ];
        }

        $requiredStock[$menuId]['quantity']
            += $quantity;
    }

    unset($item);

    $total = number_format(
        $totalCents / 100, 2, '.', ''
    );

    ksort($requiredStock);

    // Validate equipment availability
    // or deduct regular coffee stock

    $deduct = $pdo->prepare(
        "UPDATE branch_stock
         SET quantity = quantity - :deduction
         WHERE branch_id = :branch_id
         AND menu_id = :menu_id
         AND quantity >= :required_quantity"
    );

    foreach ($requiredStock as $menuId => $required) {

        if ($hasEquipment) {

            $available = loanAvailableUnits(
                $pdo,
                $branchId,
                $menuId,
                $slot['starts_at'],
                $returnDueAt,
                true
            );

            if ($available < $required['quantity']) {

                fail(
                    $pdo,
                    409,
                    'Insufficient equipment availability for ' .
                    $required['name']
                );
            }

        } else {

            $deduct->execute([
                'deduction' => $required['quantity'],
                'branch_id' => $branchId,
                'menu_id' => $menuId,
                'required_quantity' => $required['quantity']
            ]);

            if ($deduct->rowCount() !== 1) {

                fail(
                    $pdo,
                    409,
                    'Insufficient stock for ' .
                    $required['name']
                );
            }
        }
    }

    // Reserve pickup capacity

    $stmt = $pdo->prepare(
        "UPDATE pickup_slots
         SET reserved_count = reserved_count + 1
         WHERE id = :id
         AND is_active = 1
         AND starts_at > UTC_TIMESTAMP()
         AND reserved_count < capacity"
    );

    $stmt->execute(['id' => $slotId]);

    if ($stmt->rowCount() !== 1) {
        fail($pdo, 409, 'Pickup slot unavailable');
    }

    // Create order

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

    // Save ordered products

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

    $delete = $pdo->prepare(
        "DELETE FROM cart
         WHERE id = :cart_id
         AND user_id = :user_id"
    );

    foreach ($cart as $item) {

        $stmt->execute([
            'order_id' => $orderId,
            'menu_id' => $item['menu_id'],
            'name' => $item['name'],
            'size' => $item['size'],
            'quantity' => $item['quantity'],
            'unit_price' => $item['unit_price'],
            'subtotal' => $item['subtotal'],
            'is_returnable' => $item['is_returnable']
        ]);

        $delete->execute([
            'cart_id' => $item['cart_id'],
            'user_id' => $userId
        ]);
    }

    $pdo->commit();

    respond(200, [
        'success' => true,
        'message' => 'Order placed successfully',
        'order_id' => $orderId,
        'order_type' => $hasEquipment
            ? 'equipment_loan'
            : 'coffee_order',
        'branch_id' => $branchId,
        'branch' => $branch['name'],
        'pickup_slot_id' => $slotId,
        'starts_at' => str_replace(
            ' ', 'T', $slot['starts_at']
        ) . 'Z',
        'ends_at' => str_replace(
            ' ', 'T', $slot['ends_at']
        ) . 'Z',
        'return_due_at' => $returnDueAt
            ? str_replace(' ', 'T', $returnDueAt) . 'Z'
            : null,
        'total' => $total,
        'status' => 'Pending'
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Checkout failed: ' . $e->getCode());

    respond(500, [
        'success' => false,
        'message' => 'Checkout failed'
    ]);
}
