
import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl =
      'https://ashrafslayman-dev5-php-starter.wasmer.app';

  static const Duration timeout = Duration(seconds: 30);

  // GET requests
  static Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String>? params,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/$endpoint')
          .replace(queryParameters: params);

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
        },
      ).timeout(timeout);

      return handleResponse(response);
    } catch (e) {
      return connectionError();
    }
  }

  // POST requests
  static Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/$endpoint');

      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(data),
      ).timeout(timeout);

      return handleResponse(response);
    } catch (e) {
      return connectionError();
    }
  }

  // Process server response
  static Map<String, dynamic> handleResponse(
    http.Response response,
  ) {
    try {
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decoded is Map<String, dynamic>) {
        return {
          ...decoded,
          'status_code': response.statusCode,
        };
      }

      if (decoded is List) {
        return {
          'success': response.statusCode >= 200 &&
              response.statusCode < 300,
          'data': decoded,
          'status_code': response.statusCode,
        };
      }

      return {
        'success': false,
        'message': 'Invalid server response',
        'status_code': response.statusCode,
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Invalid server response',
        'status_code': response.statusCode,
      };
    }
  }

  // Connection errors
  static Map<String, dynamic> connectionError() {
    return {
      'success': false,
      'message': 'Unable to connect to CoffeeLab server',
      'status_code': 0,
    };
  }

  // Authentication for all three roles
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    required String captchaToken,
    required String role,
  }) async {
    final String endpoint;

    switch (role) {
      case 'customer':
        endpoint = 'login.php';
        break;
      case 'staff':
        endpoint = 'staffLogin.php';
        break;
      case 'admin':
        endpoint = 'adminLogin.php';
        break;
      default:
        return {
          'success': false,
          'message': 'Invalid account role',
          'status_code': 400,
        };
    }

    return post(endpoint, {
      'email': email.trim(),
      'password': password,
      'captcha_token': captchaToken,
    });
  }

  // Customer registration
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String captchaToken,
  }) {
    return post('register.php', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'captcha_token': captchaToken,
    });
  }

  // Email verification
  static Future<Map<String, dynamic>> verifyEmail({
    required String email,
    required String code,
  }) {
    return post('verifyEmail.php', {
      'email': email.trim(),
      'code': code.trim(),
    });
  }

  // Logout
  static Future<Map<String, dynamic>> logout(
    String token,
  ) {
    return post('logout.php', {
      'token': token,
    });
  }

  // Retrieve branches
  static Future<Map<String, dynamic>> getBranches() {
    return get('getBranches.php');
  }

  // Retrieve menu
  static Future<Map<String, dynamic>> getMenu() {
    return get('getMenu.php');
  }

  // Retrieve pickup slots
  static Future<Map<String, dynamic>> getPickupSlots(
    int branchId,
  ) {
    return get(
      'getPickupSlots.php',
      params: {
        'branch_id': branchId.toString(),
      },
    );
  }
}
