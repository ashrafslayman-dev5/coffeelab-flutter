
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

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        http_response_code(401);

        echo json_encode([
            'success' => false,
            'message' => 'Invalid session'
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
        "SELECT cart.id AS cart_id,
                menu.id AS menu_id,
                menu.name,
                menu.description,
                menu.price,
                menu.image,
                menu.category,
                cart.size,
                cart.quantity
         FROM cart
         INNER JOIN menu
         ON cart.menu_id = menu.id
         WHERE cart.user_id = :user_id
         ORDER BY cart.id"
    );

    $stmt->execute([
        'user_id' => $session['user_id']
    ]);

    $cart = $stmt->fetchAll(PDO::FETCH_ASSOC);

    $total = 0;

    foreach ($cart as &$item) {

        $price = (float) $item['price'];

        if ($item['size'] === 'Medium') {
            $price += 1;
        } elseif ($item['size'] === 'Large') {
            $price += 2;
        }

        $subtotal = round($price * $item['quantity'], 2);

        $item['unit_price'] = number_format(
            $price, 2, '.', ''
        );

        $item['subtotal'] = number_format(
            $subtotal, 2, '.', ''
        );

        $total += $subtotal;
    }

    unset($item);

    echo json_encode([
        'success' => true,
        'cart' => $cart,
        'total' => number_format($total, 2, '.', '')
    ]);

} catch (Throwable $e) {
    http_response_code(500);

    echo json_encode([
        'success' => false,
        'message' => 'Failed to retrieve cart'
    ]);
}
