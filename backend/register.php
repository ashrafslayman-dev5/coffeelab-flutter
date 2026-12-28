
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

$pdo = null;

try {

    define('COFFEELAB_AUTH', true);
    define('COFFEELAB_MAIL', true);

    require_once __DIR__ . '/verifyCaptcha.php';
    require_once __DIR__ . '/sendEmail.php';

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    $name = $data['name'] ?? '';
    $email = $data['email'] ?? '';
    $password = $data['password'] ?? '';
    $captchaToken = $data['captcha_token'] ?? '';

    if (!is_string($name) ||
        !is_string($email) ||
        !is_string($password)) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid information'
        ]);
    }

    $name = trim($name);
    $email = strtolower(trim($email));

    if ($name === '' ||
        strlen($name) > 100 ||
        strlen($email) > 100 ||
        !filter_var($email, FILTER_VALIDATE_EMAIL) ||
        strlen($password) < 8 ||
        strlen($password) > 72) {

        respond(400, [
            'success' => false,
            'message' => 'Enter valid registration information'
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
    $dbUsername = getenv('DB_USERNAME');
    $dbPassword = getenv('DB_PASSWORD');

    $dsn = "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4";

    $pdo = new PDO(
        $dsn, $dbUsername, $dbPassword
    );

    $pdo->setAttribute(
        PDO::ATTR_ERRMODE,
        PDO::ERRMODE_EXCEPTION
    );

    $pdo->beginTransaction();

    $stmt = $pdo->prepare(
        "SELECT id FROM users
         WHERE email = :email"
    );

    $stmt->execute([
        'email' => $email
    ]);

    if ($stmt->fetch()) {

        $pdo->rollBack();

        respond(409, [
            'success' => false,
            'message' => 'Email already registered'
        ]);
    }

    $stmt = $pdo->prepare(
        "SELECT TIMESTAMPDIFF(
            SECOND, created_at, NOW()
         ) AS elapsed_seconds
         FROM email_verifications
         WHERE email = :email
         FOR UPDATE"
    );

    $stmt->execute([
        'email' => $email
    ]);

    $pending = $stmt->fetch(PDO::FETCH_ASSOC);

    if ($pending &&
        (int)$pending['elapsed_seconds'] < 60) {

        $pdo->rollBack();

        respond(429, [
            'success' => false,
            'message' => 'Wait 60 seconds before requesting another code'
        ]);
    }

    $code = (string)random_int(100000, 999999);

    $passwordHash = password_hash(
        $password, PASSWORD_DEFAULT
    );

    $codeHash = password_hash(
        $code, PASSWORD_DEFAULT
    );

    $stmt = $pdo->prepare(
        "INSERT INTO email_verifications
         (
            email,
            name,
            password_hash,
            code_hash,
            attempts,
            created_at,
            expires_at
         )
         VALUES
         (
            :email,
            :name,
            :password_hash,
            :code_hash,
            0,
            NOW(),
            DATE_ADD(NOW(), INTERVAL 10 MINUTE)
         )
         ON DUPLICATE KEY UPDATE
            name = VALUES(name),
            password_hash = VALUES(password_hash),
            code_hash = VALUES(code_hash),
            attempts = 0,
            created_at = NOW(),
            expires_at = DATE_ADD(
                NOW(), INTERVAL 10 MINUTE
            )"
    );

    $stmt->execute([
        'email' => $email,
        'name' => $name,
        'password_hash' => $passwordHash,
        'code_hash' => $codeHash
    ]);

    $pdo->commit();

    sendVerificationEmail(
        $email,
        $name,
        $code
    );

    respond(200, [
        'success' => true,
        'message' => 'Verification code sent successfully',
        'requires_verification' => true
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Registration verification failed');

    respond(500, [
        'success' => false,
        'message' => 'Unable to complete registration request'
    ]);
}

