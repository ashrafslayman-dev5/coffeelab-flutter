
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

    $menuId = filter_var(
        $data['menu_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$menuId || $menuId < 1) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid product ID'
        ]);
    }

    $pdo->beginTransaction();

    $stmt = $pdo->prepare(
        "SELECT id, name
         FROM menu
         WHERE id = :id
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $menuId
    ]);

    $product = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$product) {

        $pdo->rollBack();

        respond(404, [
            'success' => false,
            'message' => 'Product not found'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT COUNT(*)
         FROM order_items
         WHERE menu_id = :id"
    );

    $stmt->execute([
        'id' => $menuId
    ]);

    if ((int)$stmt->fetchColumn() > 0) {

        $pdo->rollBack();

        respond(409, [
            'success' => false,
            'message' => 'Product belongs to existing orders'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT COUNT(*)
         FROM cart
         WHERE menu_id = :id"
    );

    $stmt->execute([
        'id' => $menuId
    ]);

    if ((int)$stmt->fetchColumn() > 0) {

        $pdo->rollBack();

        respond(409, [
            'success' => false,
            'message' => 'Product exists in customer carts'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT COUNT(*)
         FROM favorites
         WHERE menu_id = :id"
    );

    $stmt->execute([
        'id' => $menuId
    ]);

    if ((int)$stmt->fetchColumn() > 0) {

        $pdo->rollBack();

        respond(409, [
            'success' => false,
            'message' => 'Product exists in customer favorites'
        ]);
    }

    $stmt = $pdo->prepare(
        "DELETE FROM menu
         WHERE id = :id"
    );

    $stmt->execute([
        'id' => $menuId
    ]);

    $pdo->commit();

    respond(200, [
        'success' => true,
        'message' => 'Product deleted successfully',
        'menu_id' => $menuId,
        'name' => $product['name']
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Staff delete product request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to delete product'
    ]);
}
