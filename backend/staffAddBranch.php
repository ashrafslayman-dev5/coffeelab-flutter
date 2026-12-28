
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

    $name = $data['name'] ?? '';
    $location = $data['location'] ?? '';

    if (!is_string($name) ||
        !is_string($location)) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid branch information'
        ]);
    }

    $name = trim($name);
    $location = trim($location);

    if ($name === '' ||
        strlen($name) > 100 ||
        $location === '' ||
        strlen($location) > 150) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid branch details'
        ]);
    }

    $pdo->beginTransaction();

    $stmt = $pdo->prepare(
        "INSERT INTO branches
         (name, location, is_active)
         VALUES (:name, :location, 1)"
    );

    $stmt->execute([
        'name' => $name,
        'location' => $location
    ]);

    $branchId = (int)$pdo->lastInsertId();

    $stmt = $pdo->prepare(
        "INSERT INTO branch_stock
         (branch_id, menu_id, quantity)
         SELECT :branch_id, id, 0
         FROM menu"
    );

    $stmt->execute([
        'branch_id' => $branchId
    ]);

    $pdo->commit();

    respond(201, [
        'success' => true,
        'message' => 'Branch added successfully',
        'branch_id' => $branchId,
        'name' => $name,
        'location' => $location
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    if ($e instanceof PDOException &&
        (int)($e->errorInfo[1] ?? 0) === 1062) {

        respond(409, [
            'success' => false,
            'message' => 'Branch already exists'
        ]);
    }

    error_log('Staff add branch request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to add branch'
    ]);
}
