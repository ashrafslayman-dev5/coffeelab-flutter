
<?php

header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);

    echo json_encode([
        'success' => false,
        'message' => 'POST method required'
    ]);
    exit;
}

$host = getenv('DB_HOST');
$port = getenv('DB_PORT');
$dbname = getenv('DB_NAME');
$username = getenv('DB_USERNAME');
$password = getenv('DB_PASSWORD');

try {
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

    $menuId = filter_var(
        $data['menu_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        http_response_code(401);

        echo json_encode([
            'success' => false,
            'message' => 'Invalid session'
        ]);
        exit;
    }

    if ($menuId === false || $menuId <= 0) {
        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' => 'Invalid coffee ID'
        ]);
        exit;
    }

    $stmt = $pdo->prepare(
        "SELECT user_id FROM sessions
         WHERE token = :token
         AND expires_at > NOW()"
    );

    $stmt->execute([
        'token' => hash('sha256', $token)
    ]);

    $session = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$session) {
        http_response_code(401);

        echo json_encode([
            'success' => false,
            'message' => 'Invalid or expired session'
        ]);
        exit;
    }

    $stmt = $pdo->prepare(
        "DELETE FROM favorites
         WHERE user_id = :user_id
         AND menu_id = :menu_id"
    );

    $stmt->execute([
        'user_id' => $session['user_id'],
        'menu_id' => $menuId
    ]);

    echo json_encode([
        'success' => true,
        'message' => 'Coffee removed from favorites'
    ]);

} catch (Throwable $e) {
    http_response_code(500);

    echo json_encode([
        'success' => false,
        'message' => 'Failed to remove favorite'
    ]);
}
