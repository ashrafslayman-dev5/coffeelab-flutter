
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

    $cartId = filter_var(
        $data['cart_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $quantity = filter_var(
        $data['quantity'] ?? null,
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

    if ($cartId === false || $cartId <= 0 ||
        $quantity === false || $quantity <= 0 ||
        $quantity > 99) {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' => 'Invalid cart ID or quantity'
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
        "SELECT id FROM cart
         WHERE id = :cart_id
         AND user_id = :user_id"
    );

    $stmt->execute([
        'cart_id' => $cartId,
        'user_id' => $session['user_id']
    ]);

    if (!$stmt->fetch()) {
        http_response_code(404);

        echo json_encode([
            'success' => false,
            'message' => 'Cart item not found'
        ]);
        exit;
    }

    $stmt = $pdo->prepare(
        "UPDATE cart
         SET quantity = :quantity
         WHERE id = :cart_id
         AND user_id = :user_id"
    );

    $stmt->execute([
        'quantity' => $quantity,
        'cart_id' => $cartId,
        'user_id' => $session['user_id']
    ]);

    echo json_encode([
        'success' => true,
        'message' => 'Cart quantity updated'
    ]);

} catch (Throwable $e) {
    http_response_code(500);

    echo json_encode([
        'success' => false,
        'message' => 'Failed to update cart'
    ]);
}
