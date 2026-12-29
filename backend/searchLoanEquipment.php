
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

    if (!is_array($data)) {
        respond(400, [
            'success' => false,
            'message' => 'Invalid JSON request'
        ]);
    }

    $token = $data['token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        respond(401, [
            'success' => false,
            'message' => 'Invalid session'
        ]);
    }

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

    // Validate search filters

    $branchId = filter_var(
        $data['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $slotId = filter_var(
        $data['pickup_slot_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $quantity = filter_var(
        $data['quantity'] ?? 1,
        FILTER_VALIDATE_INT
    );

    $returnDate = parseLoanDate(
        $data['return_due_at'] ?? null
    );

    $category = $data['category'] ?? '';
    $search = $data['search'] ?? '';

    if (!$branchId || $branchId < 1 ||
        !$slotId || $slotId < 1 ||
        !$quantity || $quantity < 1 ||
        $quantity > 100000 ||
        !$returnDate ||
        !is_string($category) ||
        strlen($category) > 50 ||
        !is_string($search) ||
        strlen($search) > 100) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid search filters'
        ]);
    }

    $category = trim($category);
    $search = trim($search);

    // Validate pickup window

    $stmt = $pdo->prepare(
        "SELECT ps.*, b.name AS branch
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
        respond(404, [
            'success' => false,
            'message' => 'Pickup window unavailable'
        ]);
    }

    $start = $slot['starts_at'];

    $end = $returnDate->format(
        'Y-m-d H:i:s'
    );

    if ($end <= $slot['ends_at']) {

        respond(400, [
            'success' => false,
            'message' => 'Return time must be after pickup window'
        ]);
    }

    // Check customer scheduling conflicts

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

         LIMIT 1"
    );

    $stmt->execute([
        'user_id' => $user['id'],
        'requested_start' => $start,
        'requested_end' => $end
    ]);

    $conflict = $stmt->fetch(PDO::FETCH_ASSOC);

    if ($conflict) {

        respond(200, [
            'success' => true,
            'message' =>
                'You already have a conflicting reservation',
            'has_conflict' => true,
            'conflicting_order_id' =>
                (int)$conflict['id'],
            'total' => 0,
            'equipment' => []
        ]);
    }

    // Check pickup capacity

    if ((int)$slot['reserved_count'] >=
        (int)$slot['capacity']) {

        respond(200, [
            'success' => true,
            'message' => 'Pickup window is fully booked',
            'has_conflict' => false,
            'pickup_available' => false,
            'total' => 0,
            'equipment' => []
        ]);
    }

    $labRemaining = labAvailableAllocations($pdo, $branchId, $start, $end);
    if ($labRemaining < 1) {
        respond(200, [
            'success' => true,
            'message' => 'Laboratory capacity reached for the requested loan period',
            'has_conflict' => false,
            'pickup_available' => false,
            'lab_available_allocations' => 0,
            'total' => 0,
            'equipment' => []
        ]);
    }

    // Build equipment search query

    $sql = "SELECT
                id,
                name,
                description,
                price,
                image,
                category
            FROM menu
            WHERE is_returnable = 1";

    $params = [];

    if ($category !== '') {

        $sql .= " AND category = :category";

        $params['category'] = $category;
    }

    if ($search !== '') {

        $sql .= " AND (
            name LIKE :name
            OR description LIKE :description
        )";

        $params['name'] = '%' . $search . '%';

        $params['description'] =
            '%' . $search . '%';
    }

    $sql .= " ORDER BY name ASC";

    $stmt = $pdo->prepare($sql);
    $stmt->execute($params);

    $products = $stmt->fetchAll(
        PDO::FETCH_ASSOC
    );

    $equipment = [];

    // Filter by available units

    foreach ($products as $item) {

        $available = loanAvailableUnits(
            $pdo,
            $branchId,
            (int)$item['id'],
            $start,
            $end
        );

        if ($available < $quantity) {
            continue;
        }

        $item['id'] = (int)$item['id'];

        $item['branch_id'] = $branchId;
        $item['branch'] = $slot['branch'];

        $item['available_quantity'] = $available;
        $item['requested_quantity'] = $quantity;

        $item['is_returnable'] = true;

        $equipment[] = $item;
    }

    respond(200, [
        'success' => true,
        'message' => 'Equipment search completed',
        'has_conflict' => false,
        'pickup_available' => true,
        'lab_available_allocations' => $labRemaining,
        'branch_id' => $branchId,
        'pickup_slot_id' => $slotId,
        'starts_at' =>
            str_replace(' ', 'T', $start) . 'Z',
        'return_due_at' =>
            $returnDate->format('Y-m-d\TH:i:s\Z'),
        'total' => count($equipment),
        'equipment' => $equipment
    ]);

} catch (Throwable $e) {

    error_log('Equipment search failed');

    respond(500, [
        'success' => false,
        'message' => 'Equipment search failed'
    ]);
}
