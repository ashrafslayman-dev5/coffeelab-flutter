
<?php
require_once __DIR__ . '/cors.php';

header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function respond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

function parseUtcDate($value) {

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

        respond(401, [
            'success' => false,
            'message' => 'Invalid session token'
        ]);
    }

    $host = getenv('DB_HOST');
    $port = getenv('DB_PORT');
    $dbname = getenv('DB_NAME');
    $username = getenv('DB_USERNAME');
    $password = getenv('DB_PASSWORD');

    $dsn = "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4";

    $pdo = new PDO(
        $dsn, $username, $password
    );

    $pdo->setAttribute(
        PDO::ATTR_ERRMODE,
        PDO::ERRMODE_EXCEPTION
    );

    $stmt = $pdo->prepare(
        "SELECT users.id, users.role
         FROM users
         INNER JOIN sessions
         ON users.id = sessions.user_id
         WHERE sessions.token = :token
         AND sessions.expires_at > NOW()"
    );

    $stmt->execute([
        'token' => hash('sha256', $token)
    ]);

    $staff = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$staff) {
        respond(401, [
            'success' => false,
            'message' => 'Invalid or expired session'
        ]);
    }

    if ($staff['role'] !== 'staff') {
        respond(403, [
            'success' => false,
            'message' => 'Staff access required'
        ]);
    }

    $branchId = filter_var(
        $data['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $capacity = filter_var(
        $data['capacity'] ?? null,
        FILTER_VALIDATE_INT
    );

    $start = parseUtcDate(
        $data['starts_at'] ?? null
    );

    $end = parseUtcDate(
        $data['ends_at'] ?? null
    );

    if (!$branchId ||
        $branchId < 1 ||
        !$capacity ||
        $capacity < 1 ||
        $capacity > 100 ||
        !$start ||
        !$end) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid pickup slot information'
        ]);
    }

    $now = new DateTimeImmutable(
        'now',
        new DateTimeZone('UTC')
    );

    if ($start <= $now || $end <= $start) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid pickup time range'
        ]);
    }

    $startsAt = $start->format('Y-m-d H:i:s');
    $endsAt = $end->format('Y-m-d H:i:s');

    $pdo->beginTransaction();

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

        $pdo->rollBack();

        respond(404, [
            'success' => false,
            'message' => 'Branch not found'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT id
         FROM pickup_slots
         WHERE branch_id = :branch_id
         AND is_active = 1
         AND starts_at < :ends_at
         AND ends_at > :starts_at
         LIMIT 1
         FOR UPDATE"
    );

    $stmt->execute([
        'branch_id' => $branchId,
        'starts_at' => $startsAt,
        'ends_at' => $endsAt
    ]);

    if ($stmt->fetch()) {

        $pdo->rollBack();

        respond(409, [
            'success' => false,
            'message' => 'Pickup slot overlaps an existing time window'
        ]);
    }

    $stmt = $pdo->prepare(
        "INSERT INTO pickup_slots
         (
            branch_id,
            starts_at,
            ends_at,
            capacity,
            reserved_count,
            is_active
         )
         VALUES
         (
            :branch_id,
            :starts_at,
            :ends_at,
            :capacity,
            0,
            1
         )"
    );

    $stmt->execute([
        'branch_id' => $branchId,
        'starts_at' => $startsAt,
        'ends_at' => $endsAt,
        'capacity' => $capacity
    ]);

    $slotId = (int)$pdo->lastInsertId();

    $pdo->commit();

    respond(201, [
        'success' => true,
        'message' => 'Pickup slot created successfully',
        'slot_id' => $slotId,
        'branch_id' => $branchId,
        'branch' => $branch['name'],
        'starts_at' => $start->format('Y-m-d\TH:i:s\Z'),
        'ends_at' => $end->format('Y-m-d\TH:i:s\Z'),
        'capacity' => $capacity,
        'reserved_count' => 0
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

    error_log('Staff add pickup slot failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to create pickup slot'
    ]);
}
