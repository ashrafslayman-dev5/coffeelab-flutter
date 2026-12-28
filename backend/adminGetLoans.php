
<?php
require_once __DIR__ . '/cors.php';
header("Content-Type: application/json; charset=utf-8");
header("Cache-Control: no-store");

function respond($status, $data) {
    http_response_code($status);
    echo json_encode($data);
    exit;
}

function parseFilterDate($value) {

    if (!is_string($value)) {
        return false;
    }

    $date = DateTimeImmutable::createFromFormat(
        '!Y-m-d',
        $value,
        new DateTimeZone('Asia/Beirut')
    );

    if (!$date || $date->format('Y-m-d') !== $value) {
        return false;
    }

    return $date;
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

    if (!is_array($data)) {
        respond(400, [
            'success' => false,
            'message' => 'Invalid JSON request'
        ]);
    }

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
         JOIN users
         ON users.id = sessions.user_id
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

    // Build loan history filters

    $conditions = [
        'o.return_due_at IS NOT NULL'
    ];

    $params = [];

    // Branch filter

    if (isset($data['branch_id'])) {

        $branchId = filter_var(
            $data['branch_id'],
            FILTER_VALIDATE_INT
        );

        if (!$branchId || $branchId < 1) {

            respond(400, [
                'success' => false,
                'message' => 'Invalid branch ID'
            ]);
        }

        $conditions[] =
            'o.branch_id = :branch_id';

        $params['branch_id'] = $branchId;
    }

    // Status filter

    $status = $data['status'] ?? '';

    $allowedStatuses = [
        'Pending',
        'Confirmed',
        'Preparing',
        'Ready',
        'Collected',
        'Returned',
        'Cancelled'
    ];

    if ($status !== '') {

        if (!in_array($status, $allowedStatuses, true)) {

            respond(400, [
                'success' => false,
                'message' => 'Invalid loan status'
            ]);
        }

        $conditions[] = 'o.status = :status';
        $params['status'] = $status;
    }

    // Equipment category filter

    $category = $data['category'] ?? '';

    if ($category !== '') {

        if (!is_string($category) ||
            strlen($category) > 50) {

            respond(400, [
                'success' => false,
                'message' => 'Invalid equipment category'
            ]);
        }

        $conditions[] = "
            EXISTS (
                SELECT 1
                FROM order_items oi
                JOIN menu m
                    ON m.id = oi.menu_id
                WHERE oi.order_id = o.id
                AND oi.is_returnable = 1
                AND m.category = :category
            )";

        $params['category'] = trim($category);
    }

    // Date filters using Beirut local dates

    $utc = new DateTimeZone('UTC');

    $fromDate = null;
    $toDate = null;

    if (!empty($data['date_from'])) {

        $fromDate = parseFilterDate(
            $data['date_from']
        );

        if (!$fromDate) {
            respond(400, [
                'success' => false,
                'message' => 'Invalid starting date'
            ]);
        }

        $conditions[] =
            'ps.starts_at >= :date_from';

        $params['date_from'] = $fromDate
            ->setTimezone($utc)
            ->format('Y-m-d H:i:s');
    }

    if (!empty($data['date_to'])) {

        $toDate = parseFilterDate(
            $data['date_to']
        );

        if (!$toDate) {
            respond(400, [
                'success' => false,
                'message' => 'Invalid ending date'
            ]);
        }

        $conditions[] =
            'ps.starts_at < :date_to';

        $params['date_to'] = $toDate
            ->modify('+1 day')
            ->setTimezone($utc)
            ->format('Y-m-d H:i:s');
    }

    if ($fromDate && $toDate &&
        $fromDate > $toDate) {

        respond(400, [
            'success' => false,
            'message' => 'Ending date must follow starting date'
        ]);
    }

    // Pagination

    $page = filter_var(
        $data['page'] ?? 1,
        FILTER_VALIDATE_INT
    );

    if (!$page || $page < 1 || $page > 100000) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid page number'
        ]);
    }

    $limit = 100;
    $offset = ($page - 1) * $limit;

    $where = implode(' AND ', $conditions);

    // Common SQL joins

    $joins = "
        FROM orders o

        JOIN users u
            ON u.id = o.user_id

        LEFT JOIN branches b
            ON b.id = o.branch_id

        LEFT JOIN pickup_slots ps
            ON ps.id = o.pickup_slot_id

        WHERE $where
    ";

    // Count matching loans

    $stmt = $pdo->prepare(
        "SELECT COUNT(*) " . $joins
    );

    $stmt->execute($params);

    $total = (int)$stmt->fetchColumn();

    // Retrieve matching loans

    $sql = "
        SELECT
            o.id AS order_id,
            o.user_id,
            u.name AS customer_name,
            o.branch_id,
            b.name AS branch,
            o.status,
            o.total,
            o.created_at,
            o.pickup_slot_id,
            ps.starts_at,
            ps.ends_at,
            o.return_due_at,
            o.returned_at

        $joins

        ORDER BY o.id DESC
        LIMIT $limit OFFSET $offset
    ";

    $stmt = $pdo->prepare($sql);
    $stmt->execute($params);

    $loans = $stmt->fetchAll(
        PDO::FETCH_ASSOC
    );

    // Retrieve equipment in each loan

    $itemStmt = $pdo->prepare(
        "SELECT
            oi.menu_id,
            oi.name,
            oi.quantity,
            oi.unit_price,
            oi.subtotal,
            m.category,
            m.image
         FROM order_items oi
         LEFT JOIN menu m
            ON m.id = oi.menu_id
         WHERE oi.order_id = :order_id
         AND oi.is_returnable = 1
         ORDER BY oi.id ASC"
    );

    $now = new DateTimeImmutable(
        'now',
        $utc
    );

    foreach ($loans as &$loan) {

        $loan['order_id'] =
            (int)$loan['order_id'];

        $itemStmt->execute([
            'order_id' => $loan['order_id']
        ]);

        $loan['items'] = $itemStmt->fetchAll(
            PDO::FETCH_ASSOC
        );

        // Detect overdue equipment

        $loan['is_overdue'] = false;

        if ($loan['status'] === 'Collected' &&
            $loan['returned_at'] === null &&
            $loan['return_due_at'] !== null) {

            $due = new DateTimeImmutable(
                $loan['return_due_at'],
                $utc
            );

            $loan['is_overdue'] = $due < $now;
        }

        // Convert scheduled timestamps to ISO format

        foreach ([
            'starts_at',
            'ends_at',
            'return_due_at',
            'returned_at'
        ] as $field) {

            if ($loan[$field] !== null) {

                $loan[$field] = str_replace(
                    ' ',
                    'T',
                    $loan[$field]
                ) . 'Z';
            }
        }
    }

    unset($loan);

    respond(200, [
        'success' => true,
        'message' => 'Loan history retrieved successfully',
        'total' => $total,
        'page' => $page,
        'page_size' => $limit,
        'total_pages' => (int)ceil($total / $limit),
        'loans' => $loans
    ]);

} catch (Throwable $e) {

    error_log('Admin loan history retrieval failed');

    respond(500, [
        'success' => false,
        'message' => 'Failed to retrieve loan history'
    ]);
}
