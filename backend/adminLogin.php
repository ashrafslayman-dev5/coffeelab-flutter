
<?php
require_once __DIR__ . '/cors.php';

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

    define('COFFEELAB_AUTH', true);

    require_once __DIR__ . '/verifyCaptcha.php';

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    $captchaToken = $data['captcha_token'] ?? '';

    if (!verifyCaptcha($captchaToken)) {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' => 'CAPTCHA verification failed'
        ]);

        exit;
    }

    $email = $data['email'] ?? '';
    $userPassword = $data['password'] ?? '';

    if (!is_string($email) ||
        !is_string($userPassword) ||
        !filter_var(trim($email), FILTER_VALIDATE_EMAIL) ||
        $userPassword === '') {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' => 'Enter valid email and password'
        ]);

        exit;
    }

    $dsn = "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4";

    $pdo = new PDO($dsn, $username, $password);

    $pdo->setAttribute(
        PDO::ATTR_ERRMODE,
        PDO::ERRMODE_EXCEPTION
    );

    $stmt = $pdo->prepare(
        "SELECT id, name, email, password, role
         FROM users
         WHERE email = :email
         AND role = 'admin'"
    );

    $stmt->execute([
        'email' => trim($email)
    ]);

    $admin = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$admin ||
        !password_verify($userPassword, $admin['password'])) {

        http_response_code(401);

        echo json_encode([
            'success' => false,
            'message' => 'Invalid admin credentials'
        ]);

        exit;
    }

    $token = bin2hex(random_bytes(32));

    $stmt = $pdo->prepare(
        "INSERT INTO sessions
         (user_id, token, expires_at)
         VALUES
         (:user_id, :token,
          DATE_ADD(NOW(), INTERVAL 24 HOUR))"
    );

    $stmt->execute([
        'user_id' => $admin['id'],
        'token' => hash('sha256', $token)
    ]);

    echo json_encode([
        'success' => true,
        'message' => 'Admin login successful',
        'token' => $token,
        'user' => [
            'id' => $admin['id'],
            'name' => $admin['name'],
            'email' => $admin['email'],
            'role' => $admin['role']
        ]
    ]);

} catch (Throwable $e) {

    error_log('Admin login request failed');

    http_response_code(500);

    echo json_encode([
        'success' => false,
        'message' => 'Admin login failed'
    ]);
}

