
<?php

require_once __DIR__ . '/cors.php';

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
        file_get_contents('php://input'),
        true
    );

    $token = $data['token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        respond(401, [
            'success' => false,
            'message' => 'Invalid session'
        ]);
    }

    $host = getenv('DB_HOST');
    $port = getenv('DB_PORT');
    $dbname = getenv('DB_NAME');
    $username = getenv('DB_USERNAME');
    $password = getenv('DB_PASSWORD');

    $dsn = "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4";

    $pdo = new PDO(
        $dsn,
        $username,
        $password
    );

    $pdo->setAttribute(
        PDO::ATTR_ERRMODE,
        PDO::ERRMODE_EXCEPTION
    );

    // Validate the stored session

    $stmt = $pdo->prepare(
        "SELECT
            users.id,
            users.name,
            users.email,
            users.role
         FROM sessions
         JOIN users
            ON users.id = sessions.user_id
         WHERE sessions.token = :token
         AND sessions.expires_at > NOW()
         LIMIT 1"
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

    if (!in_array(
        $user['role'],
        ['customer', 'staff', 'admin'],
        true
    )) {

        respond(403, [
            'success' => false,
            'message' => 'Invalid account role'
        ]);
    }

    respond(200, [
        'success' => true,
        'message' => 'Session is valid',
        'user' => [
            'id' => (int)$user['id'],
            'name' => $user['name'],
            'email' => $user['email'],
            'role' => $user['role']
        ]
    ]);

} catch (Throwable $e) {

    error_log('Session validation failed');

    respond(500, [
        'success' => false,
        'message' => 'Unable to validate session'
    ]);
}
