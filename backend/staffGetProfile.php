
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
        "SELECT
            users.id,
            users.name,
            users.email,
            users.role,
            sessions.expires_at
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

    respond(200, [
        'success' => true,
        'message' => 'Staff profile retrieved successfully',
        'user' => [
            'id' => $staff['id'],
            'name' => $staff['name'],
            'email' => $staff['email'],
            'role' => $staff['role']
        ],
        'expires_at' => $staff['expires_at']
    ]);

} catch (Throwable $e) {

    error_log('Staff profile request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve staff profile'
    ]);
}
