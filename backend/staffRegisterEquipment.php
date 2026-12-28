
<?php

require_once __DIR__ . '/cors.php';

header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function respond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

function fail($pdo, $status, $message) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    respond($status, [
        'success' => false,
        'message' => $message
    ]);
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

    if (!is_array($data)) {
        fail($pdo, 400, 'Invalid request');
    }

    $token = $data['token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {

        fail($pdo, 401, 'Invalid session');
    }

    // Connect to MySQL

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
        fail($pdo, 401, 'Invalid or expired session');
    }

    if ($staff['role'] !== 'staff') {
        fail($pdo, 403, 'Staff access required');
    }

    // Validate equipment information

    foreach (['name', 'description', 'category'] as $field) {

        if (!isset($data[$field]) ||
            !is_string($data[$field])) {

            fail($pdo, 400, 'Invalid equipment information');
        }
    }

    $name = trim($data['name']);
    $description = trim($data['description']);
    $category = trim($data['category']);

    $branchId = filter_var(
        $data['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    $quantity = filter_var(
        $data['quantity'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!preg_match('/^.{1,50}$/usD', $name)) {
        fail($pdo, 400, 'Equipment name must contain 1 to 50 characters');
    }

    if (!preg_match('/^.{1,150}$/usD', $description)) {
        fail($pdo, 400, 'Description must contain 1 to 150 characters');
    }

    if (!preg_match('/^.{1,50}$/usD', $category)) {
        fail($pdo, 400, 'Invalid equipment category');
    }

    if (!$branchId || $branchId < 1) {
        fail($pdo, 400, 'Invalid branch');
    }

    if (!isset($data['quantity']) ||
        is_bool($data['quantity']) ||
        $quantity === false ||
        $quantity < 1 ||
        $quantity > 100000) {

        fail($pdo, 400, 'Invalid initial stock quantity');
    }

    $pdo->beginTransaction();

    // Validate and lock branch

    $stmt = $pdo->prepare(
        "SELECT id, name
         FROM branches
         WHERE id = :id
         AND is_active = 1
         FOR UPDATE"
    );

    $stmt->execute([
        'id' => $branchId
    ]);

    $branch = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$branch) {
        fail($pdo, 404, 'Branch not found');
    }

    // Check existing equipment

    $stmt = $pdo->prepare(
        "SELECT id
         FROM menu
         WHERE name = :name
         LIMIT 1
         FOR UPDATE"
    );

    $stmt->execute([
        'name' => $name
    ]);

    if ($stmt->fetch()) {
        fail($pdo, 409, 'Equipment name already exists');
    }

    // Register returnable equipment

    $stmt = $pdo->prepare(
        "INSERT INTO menu
        (
            name,
            description,
            category,
            price,
            image,
            is_returnable
        )
        VALUES
        (
            :name,
            :description,
            :category,
            0.00,
            '',
            1
        )"
    );

    $stmt->execute([
        'name' => $name,
        'description' => $description,
        'category' => $category
    ]);

    $menuId = (int)$pdo->lastInsertId();

    // Assign initial stock to branch

    $stmt = $pdo->prepare(
        "INSERT INTO branch_stock
        (
            branch_id,
            menu_id,
            quantity
        )
        VALUES
        (
            :branch_id,
            :menu_id,
            :quantity
        )"
    );

    $stmt->execute([
        'branch_id' => $branchId,
        'menu_id' => $menuId,
        'quantity' => $quantity
    ]);

    $pdo->commit();

    respond(201, [
        'success' => true,
        'message' => 'Equipment registered successfully',
        'menu_id' => $menuId,
        'name' => $name,
        'description' => $description,
        'category' => $category,
        'branch_id' => $branchId,
        'branch' => $branch['name'],
        'quantity' => $quantity,
        'is_returnable' => true
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Equipment registration failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to register equipment'
    ]);
}
