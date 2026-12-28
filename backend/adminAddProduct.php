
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

        respond(401, [
            'success' => false,
            'message' => 'Invalid session'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT users.id
         FROM users
         INNER JOIN sessions
         ON users.id = sessions.user_id
         WHERE sessions.token = :token
         AND sessions.expires_at > NOW()
         AND users.role = 'admin'"
    );

    $stmt->execute([
        'token' => hash('sha256', $token)
    ]);

    if (!$stmt->fetch()) {
        respond(403, [
            'success' => false,
            'message' => 'Admin access required'
        ]);
    }

    $name = trim($data['name'] ?? '');
    $description = trim($data['description'] ?? '');
    $price = $data['price'] ?? 0;
    $image = trim($data['image'] ?? '');
    $category = trim($data['category'] ?? 'coffee');

    if ($name === '' || strlen($name) > 50 ||
        $description === '' ||
        strlen($description) > 150 ||
        !is_numeric($price) ||
        !is_finite((float)$price) ||
        $price < 0.01 || $price > 999.99 ||
        strlen($image) > 100 ||
        !preg_match(
            '/^[a-zA-Z0-9_-]+\.(jpg|jpeg|png|webp)$/i',
            $image
        ) ||
        $category === '' ||
        strlen($category) > 50) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid product information'
        ]);
    }

    $stmt = $pdo->prepare(
        "INSERT INTO menu
         (name, description, price, image, category)
         VALUES
         (:name, :description, :price, :image, :category)"
    );

    $stmt->execute([
        'name' => $name,
        'description' => $description,
        'price' => number_format((float)$price, 2, '.', ''),
        'image' => $image,
        'category' => $category
    ]);

    respond(201, [
        'success' => true,
        'message' => 'Product added successfully',
        'menu_id' => $pdo->lastInsertId()
    ]);

} catch (Throwable $e) {

    respond(500, [
        'success' => false,
        'message' => 'Failed to add product'
    ]);
}
