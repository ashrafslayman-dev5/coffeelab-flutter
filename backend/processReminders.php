
<?php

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

// Protect reminder endpoint

$secret = getenv('REMINDER_SECRET');
$provided = $_SERVER['HTTP_X_REMINDER_KEY'] ?? '';

if (!$secret || !hash_equals($secret, $provided)) {
    respond(403, [
        'success' => false,
        'message' => 'Unauthorized reminder request'
    ]);
}

// Send email using Brevo

function sendReminderEmail(
    $email,
    $name,
    $subject,
    $message
) {

    $apiKey = getenv('BREVO_API_KEY');
    $senderEmail = getenv('BREVO_SENDER_EMAIL');

    $senderName = getenv('BREVO_SENDER_NAME')
        ?: 'CampusLab';

    if (!$apiKey || !$senderEmail) {
        return false;
    }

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
        'subject' => $subject,
        'textContent' => $message
    ];

    $curl = curl_init(
        'https://api.brevo.com/v3/smtp/email'
    );

    curl_setopt_array($curl, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 5,
        CURLOPT_TIMEOUT => 15,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,

        CURLOPT_HTTPHEADER => [
            'accept: application/json',
            'content-type: application/json',
            'api-key: ' . $apiKey
        ],

        CURLOPT_POSTFIELDS => json_encode($payload)
    ]);

    curl_exec($curl);

    $status = curl_getinfo(
        $curl,
        CURLINFO_HTTP_CODE
    );

    curl_close($curl);

    return $status === 201;
}

try {

    $data = json_decode(
        file_get_contents('php://input'), true
    );

    if (!is_array($data)) {
        $data = [];
    }

    $dryRun = ($data['dry_run'] ?? false) === true;

    $utc = new DateTimeZone('UTC');

    $now = new DateTimeImmutable('now', $utc);

    // Simulated time for testing only

    if ($dryRun && isset($data['preview_at'])) {

        if (!is_string($data['preview_at'])) {
            respond(400, [
                'success' => false,
                'message' => 'Invalid preview time'
            ]);
        }

        $preview = DateTimeImmutable::createFromFormat(
            '!Y-m-d\TH:i:s\Z',
            $data['preview_at'],
            $utc
        );

        if (!$preview ||
            $preview->format('Y-m-d\TH:i:s\Z')
                !== $data['preview_at']) {

            respond(400, [
                'success' => false,
                'message' => 'Invalid preview time'
            ]);
        }

        $now = $preview;
    }

    $current = $now->format('Y-m-d H:i:s');

    $cutoff = $now
        ->modify('+1 hour')
        ->format('Y-m-d H:i:s');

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

    // Find pickup and return events
    // scheduled within the next hour

    $stmt = $pdo->prepare(
        "SELECT
            o.id AS order_id,
            o.user_id,
            b.name AS branch,
            ps.starts_at AS event_time,
            'pickup' AS reminder_type
         FROM orders o
         JOIN pickup_slots ps
            ON ps.id = o.pickup_slot_id
         JOIN branches b
            ON b.id = o.branch_id
         WHERE o.status IN (
            'Pending',
            'Confirmed',
            'Preparing',
            'Ready'
         )
         AND ps.starts_at > :pickup_now
         AND ps.starts_at <= :pickup_cutoff

         UNION ALL

         SELECT
            o.id AS order_id,
            o.user_id,
            b.name AS branch,
            o.return_due_at AS event_time,
            'return' AS reminder_type
         FROM orders o
         JOIN branches b
            ON b.id = o.branch_id
         WHERE o.status = 'Collected'
         AND o.returned_at IS NULL
         AND o.return_due_at > :return_now
         AND o.return_due_at <= :return_cutoff

         ORDER BY event_time ASC"
    );

    $stmt->execute([
        'pickup_now' => $current,
        'pickup_cutoff' => $cutoff,
        'return_now' => $current,
        'return_cutoff' => $cutoff
    ]);

    $events = $stmt->fetchAll(PDO::FETCH_ASSOC);

    $sent = 0;
    $failed = 0;
    $skipped = 0;
    $previewResults = [];

    foreach ($events as $event) {

        // Retrieve customer and staff recipients

        $stmt = $pdo->prepare(
            "SELECT id, name, email, role
             FROM users
             WHERE id = :customer_id
             OR role = 'staff'"
        );

        $stmt->execute([
            'customer_id' => $event['user_id']
        ]);

        $recipients = $stmt->fetchAll(
            PDO::FETCH_ASSOC
        );

        $eventTime = new DateTimeImmutable(
            $event['event_time'],
            $utc
        );

        $localTime = $eventTime
            ->setTimezone(
                new DateTimeZone('Asia/Beirut')
            )
            ->format('d M Y, h:i A');

        $scheduledAt = $eventTime
            ->modify('-1 hour')
            ->format('Y-m-d H:i:s');

        foreach ($recipients as $recipient) {

            if (!filter_var(
                $recipient['email'],
                FILTER_VALIDATE_EMAIL
            )) {
                continue;
            }

            // Preview without sending emails

            if ($dryRun) {

                $previewResults[] = [
                    'order_id' => $event['order_id'],
                    'recipient_role' => $recipient['role'],
                    'type' => $event['reminder_type'],
                    'event_time' => $localTime
                ];

                continue;
            }

            // Prevent duplicate reminder records

            $identity = [
                'order_id' => $event['order_id'],
                'user_id' => $recipient['id'],
                'reminder_type' =>
                    $event['reminder_type']
            ];

            $stmt = $pdo->prepare(
                "INSERT IGNORE INTO reminders
                 (
                    order_id,
                    user_id,
                    reminder_type,
                    scheduled_at
                 )
                 VALUES
                 (
                    :order_id,
                    :user_id,
                    :reminder_type,
                    :scheduled_at
                 )"
            );

            $stmt->execute(array_merge(
                $identity,
                ['scheduled_at' => $scheduledAt]
            ));

            // Claim reminder before sending

            $stmt = $pdo->prepare(
                "UPDATE reminders
                 SET status = 'Sending',
                     attempts = attempts + 1
                 WHERE order_id = :order_id
                 AND user_id = :user_id
                 AND reminder_type = :reminder_type
                 AND status IN ('Pending', 'Failed')
                 AND attempts < 3"
            );

            $stmt->execute($identity);

            if ($stmt->rowCount() !== 1) {
                $skipped++;
                continue;
            }

            // Prepare email notification

            $type = $event['reminder_type'] === 'pickup'
                ? 'Pickup'
                : 'Equipment Return';

            $subject = "CampusLab $type Reminder";

            $message =
                "Hello " . $recipient['name'] . ",\n\n" .
                $type . " reminder for order #" .
                $event['order_id'] . ".\n\n" .
                "Branch: " . $event['branch'] . "\n" .
                "Scheduled time: " . $localTime .
                " (Beirut time)\n\n" .
                "Your scheduled event is within one hour.\n\n" .
                "Thank you,\nCampusLab";

            // Send email through Brevo

            $success = sendReminderEmail(
                $recipient['email'],
                $recipient['name'],
                $subject,
                $message
            );

            // Save delivery status

            $stmt = $pdo->prepare(
                "UPDATE reminders
                 SET status = :status,
                     sent_at = :sent_at
                 WHERE order_id = :order_id
                 AND user_id = :user_id
                 AND reminder_type = :reminder_type"
            );

            $stmt->execute(array_merge(
                $identity,
                [
                    'status' => $success
                        ? 'Sent'
                        : 'Failed',

                    'sent_at' => $success
                        ? gmdate('Y-m-d H:i:s')
                        : null
                ]
            ));

            if ($success) {
                $sent++;
            } else {
                $failed++;
            }
        }
    }

    respond(200, [
        'success' => true,
        'message' => 'Reminder processing completed',
        'dry_run' => $dryRun,
        'events_found' => count($events),
        'sent' => $sent,
        'failed' => $failed,
        'skipped' => $skipped,
        'preview' => $previewResults
    ]);

} catch (Throwable $e) {

    error_log('Reminder processing failed');

    respond(500, [
        'success' => false,
        'message' => 'Reminder processing failed'
    ]);
}
