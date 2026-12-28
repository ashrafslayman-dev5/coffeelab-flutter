
<?php

header("Cache-Control: no-store");

$siteKey = getenv('TURNSTILE_SITE_KEY');

if (!$siteKey) {
    http_response_code(500);
    exit('CAPTCHA configuration missing');
}

?>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">

    <meta name="viewport"
          content="width=device-width, initial-scale=1.0">

    <title>CoffeeLab CAPTCHA</title>

    <script
        src="https://challenges.cloudflare.com/turnstile/v0/api.js"
        async defer>
    </script>

    <style>
        body {
            background-color: #fff8ef;
            font-family: Arial, sans-serif;
            text-align: center;
            padding: 20px;
            color: #4b2e20;
        }

        h2 {
            margin-bottom: 10px;
        }

        .cf-turnstile {
            display: flex;
            justify-content: center;
            margin-top: 20px;
        }

        #message {
            margin-top: 20px;
            font-size: 15px;
        }
    </style>

    <script>
        function onSuccess(token) {
            document.getElementById("message").textContent =
                "Verification challenge completed";

            if (window.CaptchaChannel) {
                window.CaptchaChannel.postMessage(token);
            }
        }

        function onError() {
            document.getElementById("message").textContent =
                "Verification failed. Please try again.";
        }

        function onExpired() {
            document.getElementById("message").textContent =
                "Verification expired. Please try again.";

            if (window.CaptchaChannel) {
                window.CaptchaChannel.postMessage("");
            }
        }
    </script>

</head>

<body>

    <h2>CoffeeLab</h2>

    <p>Please verify that you are human.</p>

    <div class="cf-turnstile"
         data-sitekey="<?= htmlspecialchars(
             $siteKey, ENT_QUOTES, 'UTF-8'
         ) ?>"
         data-action="auth"
         data-callback="onSuccess"
         data-error-callback="onError"
         data-expired-callback="onExpired">
    </div>

    <p id="message"></p>

<script>
window.addEventListener('message', function(event) {

    const allowedOrigins = [
        'http://localhost:8080',
        'http://127.0.0.1:8080'
    ];

    if (!allowedOrigins.includes(event.origin)) {
        return;
    }

    if (window.parent === window ||
        event.source !== window.parent) {
        return;
    }

    if (event.data !== 'coffeelab-captcha-request') {
        return;
    }

    let token = '';

    if (typeof turnstile !== 'undefined') {
        token = turnstile.getResponse() || '';
    }

    event.source.postMessage(
        {
            type: 'coffeelab-captcha-response',
            token: token
        },
        event.origin
    );

});
</script>

</body>

</html>
