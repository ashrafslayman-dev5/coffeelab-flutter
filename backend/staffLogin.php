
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

    define('COFFEELAB_AUTH', true);

    require_once __DIR__ . '/verifyCaptcha.php';

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    $email = $data['email'] ?? '';
    $userPassword = $data['password'] ?? '';
    $captchaToken = $data['captcha_token'] ?? '';

    if (!is_string($email) ||
        !is_string($userPassword) ||
        !filter_var(trim($email), FILTER_VALIDATE_EMAIL) ||
        $userPassword === '') {

        respond(400, [
            'success' => false,
            'message' => 'Enter valid email and password'
        ]);
    }

    if (!verifyCaptcha($captchaToken)) {

        respond(400, [
            'success' => false,
            'message' => 'CAPTCHA verification failed'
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
        "SELECT id, name, email, password, role
         FROM users
         WHERE email = :email
         AND role = 'staff'"
    );

    $stmt->execute([
        'email' => strtolower(trim($email))
    ]);

    $staff = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$staff ||
        !password_verify(
            $userPassword,
            $staff['password']
        )) {

        respond(401, [
            'success' => false,
            'message' => 'Invalid staff credentials'
        ]);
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
        'user_id' => $staff['id'],
        'token' => hash('sha256', $token)
    ]);

    respond(200, [
        'success' => true,
        'message' => 'Staff login successful',
        'token' => $token,
        'user' => [
            'id' => $staff['id'],
            'name' => $staff['name'],
            'email' => $staff['email'],
            'role' => $staff['role']
        ]
    ]);

} catch (Throwable $e) {

    error_log('Staff login request failed');

    respond(500, [
        'success' => false,
        'message' => 'Staff login failed'
    ]);
}
