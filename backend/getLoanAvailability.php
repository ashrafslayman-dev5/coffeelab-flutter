
<?php

// Reusable equipment availability functions

function parseLoanDate($value) {

    if (!is_string($value)) {
        return false;
    }

    $date = DateTimeImmutable::createFromFormat(
        '!Y-m-d\TH:i:s\Z',
        $value,
        new DateTimeZone('UTC')
    );

    if (!$date ||
        $date->format('Y-m-d\TH:i:s\Z') !== $value) {
        return false;
    }

    return $date;
}

function loanAvailableUnits(
    PDO $pdo,
    int $branchId,
    int $menuId,
    string $start,
    string $end,
    bool $lock = false
): int {

    // Retrieve total equipment stock

    $sql = "SELECT quantity
            FROM branch_stock
            WHERE branch_id = :branch_id
            AND menu_id = :menu_id";

    if ($lock) {
        $sql .= " FOR UPDATE";
    }

    $stmt = $pdo->prepare($sql);

    $stmt->execute([
        'branch_id' => $branchId,
        'menu_id' => $menuId
    ]);

    $stock = (int)$stmt->fetchColumn();

    // Retrieve existing overlapping loans

    $sql = "SELECT
                oi.quantity,
                ps.starts_at,
                CASE
                    WHEN o.status = 'Collected'
                    AND o.return_due_at <= UTC_TIMESTAMP()
                    THEN '9999-12-31 23:59:59'
                    ELSE o.return_due_at
                END AS effective_end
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
            AND ps.starts_at < :ends_at
            AND (
                o.return_due_at > :starts_at
                OR (
                    o.status = 'Collected'
                    AND o.return_due_at <= UTC_TIMESTAMP()
                )
            )";

    if ($lock) {
        $sql .= " FOR UPDATE";
    }

    $stmt = $pdo->prepare($sql);

    $stmt->execute([
        'branch_id' => $branchId,
        'menu_id' => $menuId,
        'starts_at' => $start,
        'ends_at' => $end
    ]);

    $loans = $stmt->fetchAll(PDO::FETCH_ASSOC);

    // Calculate maximum simultaneous reservations

    $events = [];

    foreach ($loans as $loan) {

        $from = max($start, $loan['starts_at']);
        $to = min($end, $loan['effective_end']);
        $quantity = (int)$loan['quantity'];

        if ($from >= $to) {
            continue;
        }

        $events[$from] =
            ($events[$from] ?? 0) + $quantity;

        $events[$to] =
            ($events[$to] ?? 0) - $quantity;
    }

    ksort($events);

    $reserved = 0;
    $maximumReserved = 0;

    foreach ($events as $change) {

        $reserved += $change;

        $maximumReserved = max(
            $maximumReserved,
            $reserved
        );
    }

    return max(0, $stock - $maximumReserved);
}

// Allow checkout to reuse these functions

if (defined('COFFEELAB_INTERNAL')) {
    return;
}

header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function loanRespond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    loanRespond(405, [
        'success' => false,
        'message' => 'GET method required'
    ]);
}

try {

    $branchId = filter_var(
        $_GET['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $slotId = filter_var(
        $_GET['pickup_slot_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $returnDate = parseLoanDate(
        $_GET['return_due_at'] ?? null
    );

    if (!$branchId || $branchId < 1 ||
        !$slotId || $slotId < 1 ||
        !$returnDate) {

        loanRespond(400, [
            'success' => false,
            'message' => 'Invalid loan information'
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

    // Validate branch and pickup time

    $stmt = $pdo->prepare(
        "SELECT ps.*
         FROM pickup_slots ps
         JOIN branches b ON b.id = ps.branch_id
         WHERE ps.id = :slot_id
         AND ps.branch_id = :branch_id
         AND ps.is_active = 1
         AND b.is_active = 1
         AND ps.starts_at > UTC_TIMESTAMP()"
    );

    $stmt->execute([
        'slot_id' => $slotId,
        'branch_id' => $branchId
    ]);

    $slot = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$slot) {
        loanRespond(404, [
            'success' => false,
            'message' => 'Pickup slot unavailable'
        ]);
    }

    $start = $slot['starts_at'];
    $end = $returnDate->format('Y-m-d H:i:s');

    if ($end <= $slot['ends_at']) {
        loanRespond(400, [
            'success' => false,
            'message' => 'Return time must be after pickup window'
        ]);
    }

    $pickupAvailable =
        (int)$slot['reserved_count'] <
        (int)$slot['capacity'];

    // Retrieve returnable equipment

    $stmt = $pdo->query(
        "SELECT id, name, description,
                price, image, category
         FROM menu
         WHERE is_returnable = 1
         ORDER BY id ASC"
    );

    $equipment = $stmt->fetchAll(
        PDO::FETCH_ASSOC
    );

    foreach ($equipment as &$item) {

        $item['available_quantity'] =
            loanAvailableUnits(
                $pdo,
                $branchId,
                (int)$item['id'],
                $start,
                $end
            );

        $item['available'] =
            $pickupAvailable &&
            $item['available_quantity'] > 0;
    }

    unset($item);

    loanRespond(200, [
        'success' => true,
        'message' => 'Loan availability retrieved successfully',
        'branch_id' => $branchId,
        'pickup_slot_id' => $slotId,
        'pickup_available' => $pickupAvailable,
        'return_due_at' =>
            $returnDate->format('Y-m-d\TH:i:s\Z'),
        'total' => count($equipment),
        'equipment' => $equipment
    ]);

} catch (Throwable $e) {

    error_log('Loan availability request failed');

    loanRespond(500, [
        'success' => false,
        'message' => 'Failed to retrieve loan availability'
    ]);
}
