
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

    // Database connection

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

    // Validate admin session

    $stmt = $pdo->prepare(
        "SELECT users.id, users.role
         FROM sessions
         JOIN users ON users.id = sessions.user_id
         WHERE sessions.token = :token
         AND sessions.expires_at > NOW()"
    );

    $stmt->execute([
        'token' => hash('sha256', $token)
    ]);

    $admin = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$admin) {

        respond(401, [
            'success' => false,
            'message' => 'Invalid or expired session'
        ]);
    }

    if ($admin['role'] !== 'admin') {

        respond(403, [
            'success' => false,
            'message' => 'Admin access required'
        ]);
    }

    // General statistics

    $statistics = [

        'total_customers' => (int)$pdo->query(
            "SELECT COUNT(*) FROM users
             WHERE role = 'customer'"
        )->fetchColumn(),

        'total_staff' => (int)$pdo->query(
            "SELECT COUNT(*) FROM users
             WHERE role = 'staff'"
        )->fetchColumn(),

        'total_branches' => (int)$pdo->query(
            "SELECT COUNT(*) FROM branches
             WHERE is_active = 1"
        )->fetchColumn(),

        'total_products' => (int)$pdo->query(
            "SELECT COUNT(*) FROM menu
             WHERE is_returnable = 0"
        )->fetchColumn(),

        'total_equipment' => (int)$pdo->query(
            "SELECT COUNT(*) FROM menu
             WHERE is_returnable = 1"
        )->fetchColumn(),

        'total_equipment_units' => (int)$pdo->query(
            "SELECT COALESCE(SUM(bs.quantity), 0)
             FROM branch_stock bs
             JOIN menu m ON m.id = bs.menu_id
             WHERE m.is_returnable = 1"
        )->fetchColumn(),

        'total_orders' => (int)$pdo->query(
            "SELECT COUNT(*) FROM orders"
        )->fetchColumn(),

        'total_loans' => (int)$pdo->query(
            "SELECT COUNT(*) FROM orders
             WHERE return_due_at IS NOT NULL"
        )->fetchColumn(),

        'upcoming_loans' => (int)$pdo->query(
            "SELECT COUNT(*)
             FROM orders o
             JOIN pickup_slots ps
             ON ps.id = o.pickup_slot_id
             WHERE o.return_due_at IS NOT NULL
             AND o.status IN (
                'Pending',
                'Confirmed',
                'Preparing',
                'Ready'
             )
             AND ps.starts_at > UTC_TIMESTAMP()"
        )->fetchColumn(),

        'active_loans' => (int)$pdo->query(
            "SELECT COUNT(*) FROM orders
             WHERE return_due_at IS NOT NULL
             AND returned_at IS NULL
             AND status = 'Collected'"
        )->fetchColumn(),

        'returned_loans' => (int)$pdo->query(
            "SELECT COUNT(*) FROM orders
             WHERE return_due_at IS NOT NULL
             AND status = 'Returned'"
        )->fetchColumn(),

        'cancelled_loans' => (int)$pdo->query(
            "SELECT COUNT(*) FROM orders
             WHERE return_due_at IS NOT NULL
             AND status = 'Cancelled'"
        )->fetchColumn(),

        'overdue_loans' => (int)$pdo->query(
            "SELECT COUNT(*) FROM orders
             WHERE status = 'Collected'
             AND returned_at IS NULL
             AND return_due_at < UTC_TIMESTAMP()"
        )->fetchColumn()
    ];

    // Staff directory

    $staff = $pdo->query(
        "SELECT id, name, email, role
         FROM users
         WHERE role = 'staff'
         ORDER BY name ASC"
    )->fetchAll(PDO::FETCH_ASSOC);

    // Branch directory

    $branches = $pdo->query(
        "SELECT id, name, location, is_active
         FROM branches
         ORDER BY id ASC"
    )->fetchAll(PDO::FETCH_ASSOC);

    // Equipment and product inventory

    $inventory = $pdo->query(
        "SELECT
            m.id AS menu_id,
            m.name,
            m.description,
            m.category,
            m.price,
            m.image,
            m.is_returnable,
            bs.branch_id,
            b.name AS branch,
            COALESCE(bs.quantity, 0) AS quantity
         FROM menu m
         CROSS JOIN branches b
         LEFT JOIN branch_stock bs
            ON bs.menu_id = m.id
            AND bs.branch_id = b.id
         ORDER BY b.id, m.id"
    )->fetchAll(PDO::FETCH_ASSOC);

    // Correct branch IDs for missing stock records

    foreach ($inventory as &$item) {
        $item['quantity'] = (int)$item['quantity'];
        $item['is_returnable'] =
            (bool)$item['is_returnable'];
    }

    unset($item);

    // Pickup availability windows

    $windows = $pdo->query(
        "SELECT
            ps.id AS slot_id,
            ps.branch_id,
            b.name AS branch,
            ps.starts_at,
            ps.ends_at,
            ps.capacity,
            ps.reserved_count,
            ps.capacity - ps.reserved_count
                AS remaining,
            ps.is_active
         FROM pickup_slots ps
         JOIN branches b
            ON b.id = ps.branch_id
         ORDER BY ps.starts_at ASC"
    )->fetchAll(PDO::FETCH_ASSOC);

    foreach ($windows as &$window) {

        $window['starts_at'] = str_replace(
            ' ', 'T', $window['starts_at']
        ) . 'Z';

        $window['ends_at'] = str_replace(
            ' ', 'T', $window['ends_at']
        ) . 'Z';
    }

    unset($window);

    // Top borrowers

    $topBorrowers = $pdo->query(
        "SELECT
            u.id AS user_id,
            u.name,
            COUNT(o.id) AS total_loans
         FROM users u
         JOIN orders o
            ON o.user_id = u.id
         WHERE u.role = 'customer'
         AND o.return_due_at IS NOT NULL
         AND o.status NOT IN (
            'Cancelled',
            'Canceled',
            'Rejected'
         )
         GROUP BY u.id, u.name
         ORDER BY total_loans DESC, u.id ASC
         LIMIT 10"
    )->fetchAll(PDO::FETCH_ASSOC);

    // Most requested equipment

    $topEquipment = $pdo->query(
        "SELECT
            oi.menu_id,
            oi.name,
            SUM(oi.quantity) AS total_units,
            COUNT(DISTINCT oi.order_id)
                AS total_loans
         FROM order_items oi
         JOIN orders o
            ON o.id = oi.order_id
         WHERE oi.is_returnable = 1
         AND o.return_due_at IS NOT NULL
         AND o.status NOT IN (
            'Cancelled',
            'Canceled',
            'Rejected'
         )
         GROUP BY oi.menu_id, oi.name
         ORDER BY total_units DESC, oi.name ASC
         LIMIT 10"
    )->fetchAll(PDO::FETCH_ASSOC);

    // Recent loan history

    $recentLoans = $pdo->query(
        "SELECT
            o.id AS order_id,
            u.name AS customer_name,
            b.name AS branch,
            o.total,
            o.status,
            ps.starts_at,
            o.return_due_at,
            o.returned_at
         FROM orders o
         JOIN users u
            ON u.id = o.user_id
         LEFT JOIN branches b
            ON b.id = o.branch_id
         LEFT JOIN pickup_slots ps
            ON ps.id = o.pickup_slot_id
         WHERE o.return_due_at IS NOT NULL
         ORDER BY o.id DESC
         LIMIT 100"
    )->fetchAll(PDO::FETCH_ASSOC);

    foreach ($recentLoans as &$loan) {

        foreach ([
            'starts_at',
            'return_due_at',
            'returned_at'
        ] as $field) {

            if ($loan[$field] !== null) {
                $loan[$field] = str_replace(
                    ' ', 'T', $loan[$field]
                ) . 'Z';
            }
        }
    }

    unset($loan);

    // Return dashboard information

    respond(200, [
        'success' => true,
        'message' => 'Admin dashboard retrieved successfully',
        'statistics' => $statistics,
        'staff' => $staff,
        'branches' => $branches,
        'inventory' => $inventory,
        'availability_windows' => $windows,
        'top_borrowers' => $topBorrowers,
        'top_equipment' => $topEquipment,
        'recent_loans' => $recentLoans
    ]);

} catch (Throwable $e) {

    error_log('Admin dashboard retrieval failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve admin dashboard'
    ]);
}
