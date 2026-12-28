
<?php

header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function respond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond(405, [
        'success' => false,
        'message' => 'GET method required'
    ]);
}

try {

    $branchId = filter_var(
        $_GET['branch_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$branchId || $branchId < 1) {
        respond(400, [
            'success' => false,
            'message' => 'Invalid branch ID'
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
        "SELECT id, name, location
         FROM branches
         WHERE id = :id
         AND is_active = 1"
    );

    $stmt->execute([
        'id' => $branchId
    ]);

    $branch = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$branch) {
        respond(404, [
            'success' => false,
            'message' => 'Branch not found'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT
            menu.id,
            menu.name,
            menu.description,
            menu.price,
            menu.image,
            menu.category,
            COALESCE(branch_stock.quantity, 0)
                AS quantity
         FROM menu
         LEFT JOIN branch_stock
         ON branch_stock.menu_id = menu.id
         AND branch_stock.branch_id = :branch_id
         ORDER BY menu.id ASC"
    );

    $stmt->execute([
        'branch_id' => $branchId
    ]);

    $products = $stmt->fetchAll(PDO::FETCH_ASSOC);

    $availableCount = 0;

    foreach ($products as &$product) {

        $product['id'] = (int)$product['id'];
        $product['price'] = (float)$product['price'];
        $product['quantity'] = (int)$product['quantity'];

        $product['available'] =
            $product['quantity'] > 0;

        if ($product['available']) {
            $availableCount++;
        }
    }

    unset($product);

    respond(200, [
        'success' => true,
        'message' => 'Branch products retrieved successfully',
        'branch' => $branch,
        'total' => count($products),
        'available_count' => $availableCount,
        'products' => $products
    ]);

} catch (Throwable $e) {

    error_log('Available products request failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve branch products'
    ]);
}
