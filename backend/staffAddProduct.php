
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
            'message' => 'Invalid session'
        ]);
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
         JOIN users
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

    // Validate product information

    $name = $data['name'] ?? '';
    $description = $data['description'] ?? '';
    $price = $data['price'] ?? '';
    $image = $data['image'] ?? '';
    $category = $data['category'] ?? '';

    $isReturnable = $data['is_returnable'] ?? 0;

    if (!is_string($name) ||
        !is_string($description) ||
        !is_string($image) ||
        !is_string($category) ||
        !is_numeric($price) ||
        !in_array($isReturnable, [0, 1, false, true], true)) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid product information'
        ]);
    }

    $name = trim($name);
    $description = trim($description);
    $image = trim($image);
    $category = trim($category);
    $price = round((float)$price, 2);
    $isReturnable = (int)$isReturnable;

    if ($name === '' ||
        strlen($name) > 50 ||
        $description === '' ||
        strlen($description) > 150 ||
        !is_finite($price) ||
        $price < 0 ||
        $price > 999.99 ||
        ($isReturnable === 0 && $price <= 0) ||
        strlen($image) > 100 ||
        !preg_match('/^[a-zA-Z0-9_-]+\.(jpg|jpeg|png|webp)$/i', $image) ||
        $category === '' ||
        strlen($category) > 50) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid product details'
        ]);
    }

    // Create product or equipment

    $stmt = $pdo->prepare(
        "INSERT INTO menu
         (
            name,
            description,
            price,
            image,
            category,
            is_returnable
         )
         VALUES
         (
            :name,
            :description,
            :price,
            :image,
            :category,
            :is_returnable
         )"
    );

    $stmt->execute([
        'name' => $name,
        'description' => $description,
        'price' => number_format($price, 2, '.', ''),
        'image' => $image,
        'category' => $category,
        'is_returnable' => $isReturnable
    ]);

    $menuId = (int)$pdo->lastInsertId();

    respond(201, [
        'success' => true,
        'message' => 'Product added successfully',
        'menu_id' => $menuId,
        'name' => $name,
        'is_returnable' => (bool)$isReturnable
    ]);

} catch (Throwable $e) {

    error_log('Staff product creation failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to add product'
    ]);
}
