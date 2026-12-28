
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

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    $email = $data['email'] ?? '';
    $code = $data['code'] ?? '';

    if (!is_string($email) ||
        !is_string($code)) {

        respond(400, [
            'success' => false,
            'message' => 'Invalid verification information'
        ]);
    }

    $email = strtolower(trim($email));
    $code = trim($code);

    if (!filter_var($email, FILTER_VALIDATE_EMAIL) ||
        strlen($email) > 100 ||
        !preg_match('/^[0-9]{6}$/D', $code)) {

        respond(400, [
            'success' => false,
            'message' => 'Enter a valid email and six-digit code'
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

    $pdo->beginTransaction();

    $stmt = $pdo->prepare(
        "SELECT *,
         (expires_at <= NOW()) AS expired
         FROM email_verifications
         WHERE email = :email
         FOR UPDATE"
    );

    $stmt->execute([
        'email' => $email
    ]);

    $verification = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$verification) {

        $pdo->rollBack();

        respond(404, [
            'success' => false,
            'message' => 'No pending registration found'
        ]);
    }

    if ((int)$verification['expired'] === 1) {

        $pdo->rollBack();

        respond(400, [
            'success' => false,
            'message' => 'Verification code expired. Request a new code'
        ]);
    }

    if ((int)$verification['attempts'] >= 5) {

        $pdo->rollBack();

        respond(429, [
            'success' => false,
            'message' => 'Too many incorrect attempts. Request a new code'
        ]);
    }

    if (!password_verify(
        $code,
        $verification['code_hash']
    )) {

        $stmt = $pdo->prepare(
            "UPDATE email_verifications
             SET attempts = attempts + 1
             WHERE email = :email"
        );

        $stmt->execute([
            'email' => $email
        ]);

        $pdo->commit();

        respond(400, [
            'success' => false,
            'message' => 'Incorrect verification code',
            'remaining_attempts' =>
                4 - (int)$verification['attempts']
        ]);
    }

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
        "INSERT INTO users
         (name, email, password, role)
         VALUES
         (:name, :email, :password, 'customer')"
    );

    $stmt->execute([
        'name' => $verification['name'],
        'email' => $email,
        'password' => $verification['password_hash']
    ]);

    $userId = $pdo->lastInsertId();

    $stmt = $pdo->prepare(
        "DELETE FROM email_verifications
         WHERE email = :email"
    );

    $stmt->execute([
        'email' => $email
    ]);

    $pdo->commit();

    respond(201, [
        'success' => true,
        'message' => 'Email verified and account created successfully',
        'user' => [
            'id' => $userId,
            'name' => $verification['name'],
            'email' => $email,
            'role' => 'customer'
        ]
    ]);

} catch (PDOException $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    if (($e->errorInfo[1] ?? 0) == 1062) {
        respond(409, [
            'success' => false,
            'message' => 'Email already registered'
        ]);
    }

    error_log('Email verification database error');

    respond(500, [
        'success' => false,
        'message' => 'Email verification failed'
    ]);

} catch (Throwable $e) {

    if ($pdo && $pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log('Email verification failed');

    respond(500, [
        'success' => false,
        'message' => 'Email verification failed'
    ]);
}
