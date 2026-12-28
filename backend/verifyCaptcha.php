
<?php

function verifyCaptcha($token) {

    if (!is_string($token) ||
        $token === '' ||
        strlen($token) > 2048) {

        error_log('Turnstile: Missing or invalid token');

        return false;
    }

    $secret = getenv('TURNSTILE_SECRET_KEY');

    if (!$secret) {

        error_log('Turnstile: Secret key missing');

        throw new RuntimeException(
            'CAPTCHA secret missing'
        );
    }

    $url = 'https://challenges.cloudflare.com/turnstile/v0/siteverify';

    $data = http_build_query([
        'secret' => $secret,
        'response' => $token
    ]);

    $ch = curl_init($url);

    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => $data,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 5,
        CURLOPT_TIMEOUT => 10,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,

        CURLOPT_HTTPHEADER => [
            'Content-Type: application/x-www-form-urlencoded'
        ]
    ]);

    $response = curl_exec($ch);

    $status = curl_getinfo(
        $ch, CURLINFO_HTTP_CODE
    );

    curl_close($ch);

    if ($response === false || $status !== 200) {

        error_log(
            'Turnstile HTTP error: ' . $status
        );

        throw new RuntimeException(
            'CAPTCHA service unavailable'
        );
    }

    $result = json_decode($response, true);

    if (!is_array($result)) {

        error_log('Turnstile: Invalid JSON response');

        throw new RuntimeException(
            'CAPTCHA service unavailable'
        );
    }

    error_log(
        'Turnstile result: ' . json_encode([
            'success' => $result['success'] ?? false,
            'errors' => $result['error-codes'] ?? [],
            'hostname' => $result['hostname'] ?? '',
            'action' => $result['action'] ?? ''
        ])
    );

    return
        ($result['success'] ?? false) === true &&
        ($result['hostname'] ?? '') ===
        'ashrafslayman-dev5-php-starter.wasmer.app' &&
        ($result['action'] ?? '') === 'auth';
}

if (!defined('COFFEELAB_AUTH')) {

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

    try {

        $data = json_decode(
            file_get_contents('php://input'), true
        );

        $token = $data['captcha_token'] ?? '';

        if (!verifyCaptcha($token)) {

            http_response_code(400);

            echo json_encode([
                'success' => false,
                'message' => 'CAPTCHA verification failed'
            ]);

            exit;
        }

        echo json_encode([
            'success' => true,
            'message' => 'CAPTCHA verified successfully'
        ]);

    } catch (Throwable $e) {

        error_log('CAPTCHA verification service error');

        http_response_code(503);

        echo json_encode([
            'success' => false,
            'message' => 'CAPTCHA service unavailable'
        ]);
    }
}

