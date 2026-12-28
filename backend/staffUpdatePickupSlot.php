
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

    // Validate input

    $branchId = filter_var(
        $data['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $slotId = filter_var(
        $data['slot_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $capacity = filter_var(
        $data['capacity'] ?? null,
        FILTER_VALIDATE_INT
    );

    $start = parseLoanDate(
        $data['starts_at'] ?? null
    );

    $end = parseLoanDate(
        $data['ends_at'] ?? null
    );

    if (!$branchId || $branchId < 1 ||
        !$slotId || $slotId < 1 ||
        !$capacity || $capacity < 1 ||
        $capacity > 100 ||
        !$start || !$end ||
        $end <= $start) {

        fail($pdo, 400, 'Invalid pickup slot information');
    }

    $startsAt = $start->format('Y-m-d H:i:s');
    $endsAt = $end->format('Y-m-d H:i:s');

    $pdo->beginTransaction();

    // Lock branch

    $stmt = $pdo->prepare(
        "SELECT id FROM branches
         WHERE id = :id
         AND is_active = 1
         FOR UPDATE"
    );

    $stmt->execute(['id' => $branchId]);

    if (!$stmt->fetch()) {
        fail($pdo, 404, 'Branch not found');
    }

    // Lock existing pickup slot

    $stmt = $pdo->prepare(
        "SELECT *
         FROM pickup_slots
         WHERE id = :id
         AND branch_id = :branch_id
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $slotId,
        'branch_id' => $branchId
    ]);

    $slot = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$slot) {
        fail($pdo, 404, 'Pickup slot not found');
    }

    $now = $pdo->query(
        "SELECT UTC_TIMESTAMP()"
    )->fetchColumn();

    if ($slot['starts_at'] <= $now ||
        $startsAt <= $now) {

        fail(
            $pdo,
            409,
            'Cannot modify past or started pickup windows'
        );
    }

    // Protect existing reservations

    if ($capacity < (int)$slot['reserved_count']) {

        fail(
            $pdo,
            409,
            'Capacity cannot be lower than existing reservations'
        );
    }

    $timeChanged =
        $startsAt !== $slot['starts_at'] ||
        $endsAt !== $slot['ends_at'];

    if ($timeChanged) {

        $stmt = $pdo->prepare(
            "SELECT id FROM orders
             WHERE pickup_slot_id = :slot_id
             LIMIT 1"
        );

        $stmt->execute([
            'slot_id' => $slotId
        ]);

        if ($stmt->fetch() ||
            (int)$slot['reserved_count'] > 0) {

            fail(
                $pdo,
                409,
                'Cannot change a pickup window linked to existing orders'
            );
        }
    }

    // Prevent overlapping pickup windows

    $stmt = $pdo->prepare(
        "SELECT id
         FROM pickup_slots
         WHERE branch_id = :branch_id
         AND id <> :slot_id
         AND is_active = 1
         AND starts_at < :ends_at
         AND ends_at > :starts_at
         LIMIT 1
         FOR UPDATE"
    );

    $stmt->execute([
        'branch_id' => $branchId,
        'slot_id' => $slotId,
        'starts_at' => $startsAt,
        'ends_at' => $endsAt
    ]);

    if ($stmt->fetch()) {

        fail(
            $pdo,
            409,
            'Pickup window overlaps an existing window'
        );
    }

    // Save updated pickup slot

    $stmt = $pdo->prepare(
        "UPDATE pickup_slots
         SET starts_at = :starts_at,
             ends_at = :ends_at,
             capacity = :capacity
         WHERE id = :id"
    );

    $stmt->execute([
        'starts_at' => $startsAt,
        'ends_at' => $endsAt,
        'capacity' => $capacity,
        'id' => $slotId
    ]);

    $pdo->commit();

    respond(200, [
        'success' => true,
        'message' => 'Pickup slot updated successfully',
        'slot_id' => $slotId,
        'branch_id' => $branchId,
        'starts_at' => $start->format('Y-m-d\TH:i:s\Z'),
        'ends_at' => $end->format('Y-m-d\TH:i:s\Z'),
        'capacity' => $capacity,
        'reserved_count' => (int)$slot['reserved_count'],
        'remaining' =>
            $capacity - (int)$slot['reserved_count']
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    if ($e instanceof PDOException &&
        (int)($e->errorInfo[1] ?? 0) === 1062) {

        respond(409, [
            'success' => false,
            'message' => 'Pickup slot already exists'
        ]);
    }

    error_log('Pickup slot update failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to update pickup slot'
    ]);
}
