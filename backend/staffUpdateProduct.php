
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

    $menuId = filter_var(
        $data['menu_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $name = $data['name'] ?? '';
    $description = $data['description'] ?? '';
    $price = $data['price'] ?? '';
    $image = $data['image'] ?? '';
    $category = $data['category'] ?? '';

    if (!$menuId ||
        $menuId < 1 ||
        !is_string($name) ||
        !is_string($description) ||
        !is_string($image) ||
        !is_string($category) ||
        !is_numeric($price)) {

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

    if ($name === '' ||
        strlen($name) > 50 ||
        $description === '' ||
        strlen($description) > 150 ||
        !is_finite($price) ||
        $price <= 0 ||
        $price > 999.99 ||
        strlen($image) > 100 ||
        !preg_match('/^[a-zA-Z0-9_-]+\.(jpg|jpeg|png|webp)$/i', $image) ||
        $category === '' ||
        strlen($category) > 50) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid product details'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT id FROM menu
         WHERE id = :id"
    );

    $stmt->execute([
        'id' => $menuId
    ]);

    if (!$stmt->fetch()) {
        respond(404, [
            'success' => false,
            'message' => 'Product not found'
        ]);
    }

    $stmt = $pdo->prepare(
        "UPDATE menu
         SET name = :name,
             description = :description,
             price = :price,
             image = :image,
             category = :category
         WHERE id = :id"
    );

    $stmt->execute([
        'name' => $name,
        'description' => $description,
        'price' => number_format($price, 2, '.', ''),
        'image' => $image,
        'category' => $category,
        'id' => $menuId
    ]);

    respond(200, [
        'success' => true,
        'message' => 'Product updated successfully',
        'menu_id' => $menuId,
        'changed' => $stmt->rowCount() > 0
    ]);

} catch (Throwable $e) {

    error_log('Staff update product request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to update product'
    ]);
}
