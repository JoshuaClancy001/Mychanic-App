import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/shop.dart';
import '../models/enums.dart';
import '../utils/environment_config.dart';

class ShopService {
  static SupabaseClient get _client => Supabase.instance.client;

  /// Fetch every shop in the system.
  /// Intended for admin users — the Supabase RLS policy should enforce this.
  static Future<List<Shop>> getAllShops() async {
    try {
      final response = await _client
          .from('shops')
          .select('*')
          .eq('status', ShopStatus.active.toJson())
          .order('name');

      return (response as List).map((s) => Shop.fromJson(s)).toList();
    } catch (e) {
      return [];
    }
  }

  /// Create a brand-new shop via the backend API.
  /// Returns the new [Shop] on success, or throws with a descriptive message.
  static Future<Shop> createShop({
    required String name,
    required String shopType,
    required String address,
    required String city,
    required String state,
    required String zip,
    String? phone,
  }) async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw Exception('You must be logged in to create a shop.');
    }

    final uri = Uri.parse('${EnvironmentConfig.apiBaseUrl}/api/shops/create');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${session.accessToken}',
        'ngrok-skip-browser-warning': 'true',
      },
      body: jsonEncode({
        'shopName': name.trim(),
        'shopType': shopType,
        'address': address.trim(),
        'city': city.trim(),
        'state': state.trim(),
        'zip': zip.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      }),
    );

    // Debug: print the actual URL and response so we can see what's coming back.
    debugPrint(
      '[ShopService] POST ${EnvironmentConfig.apiBaseUrl}/api/shops/create',
    );
    debugPrint('[ShopService] Status: ${response.statusCode}');
    debugPrint(
      '[ShopService] Body: ${response.body.substring(0, response.body.length.clamp(0, 300))}',
    );

    // Guard against HTML error pages (ngrok warning, Next.js 404, etc.)
    final contentType = response.headers['content-type'] ?? '';
    if (!contentType.contains('application/json')) {
      throw Exception(
        'Unexpected response from server (status ${response.statusCode}). '
        'Check that the API server is running and the URL is correct.\n'
        'URL: ${EnvironmentConfig.apiBaseUrl}/api/shops/create',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 200 || response.statusCode == 201) {
      return Shop.fromJson(data['shop'] as Map<String, dynamic>);
    }

    final message =
        data['error'] as String? ??
        data['message'] as String? ??
        'Failed to create shop (${response.statusCode})';
    throw Exception(message);
  }
}
