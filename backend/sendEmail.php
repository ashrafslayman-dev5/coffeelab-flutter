
<?php

if (!defined('COFFEELAB_MAIL')) {
    http_response_code(404);
    exit;
}

function sendVerificationEmail($email, $name, $code) {

    $apiKey = getenv('BREVO_API_KEY');
    $senderEmail = getenv('BREVO_SENDER_EMAIL');
    $senderName = getenv('BREVO_SENDER_NAME');

    if (!$apiKey || !$senderEmail || !$senderName) {
        throw new RuntimeException(
            'Email configuration missing'
        );
    }

    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        throw new RuntimeException(
            'Invalid recipient email'
        );
    }

    $safeName = htmlspecialchars(
        $name, ENT_QUOTES, 'UTF-8'
    );

    $safeCode = htmlspecialchars(
        (string)$code, ENT_QUOTES, 'UTF-8'
    );

    $html = "
    <html>
    <body style='background:#fff8ef;padding:25px;
                 font-family:Arial;color:#4b2e20;'>

        <div style='max-width:500px;margin:auto;
                    background:white;padding:25px;
                    border-radius:12px;'>

            <h1 style='text-align:center;'>
                CampusLab
            </h1>

            <h2>Verify your email</h2>

            <p>Hello $safeName,</p>

            <p>Enter the following verification code
               to complete your registration.</p>

            <div style='background:#fff8ef;
                        padding:20px;
                        text-align:center;
                        font-size:32px;
                        letter-spacing:8px;
                        font-weight:bold;'>

                $safeCode

            </div>

            <p>This code expires in 10 minutes.</p>

            <p>If you did not request this code,
               please ignore this email.</p>

            <p>Thank you,<br>CampusLab Team</p>

        </div>

    </body>
    </html>";

    $payload = [
        'sender' => [
            'name' => $senderName,
            'email' => $senderEmail
        ],
        'to' => [
            [
                'email' => $email,
                'name' => $name
            ]
        ],
        'subject' => 'CampusLab Email Verification',
        'htmlContent' => $html
    ];

    $ch = curl_init(
        'https://api.brevo.com/v3/smtp/email'
    );

    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 20,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,

        CURLOPT_HTTPHEADER => [
            'accept: application/json',
            'content-type: application/json',
            'api-key: ' . $apiKey
        ],

        CURLOPT_POSTFIELDS => json_encode(
            $payload, JSON_THROW_ON_ERROR
        )
    ]);

    $response = curl_exec($ch);

    $status = curl_getinfo(
        $ch, CURLINFO_HTTP_CODE
    );

    curl_close($ch);

    if ($response === false || $status !== 201) {

        error_log(
            'Brevo email request failed. HTTP: ' .
            $status
        );

        throw new RuntimeException(
            'Failed to send verification email'
        );
    }

    return true;
}
