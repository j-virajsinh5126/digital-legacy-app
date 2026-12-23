
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AccountDeletionService {
  static const String _baseUrl =
      'https://digital-legacy-admin-api.onrender.com';

  Future<void> deleteCurrentAccount() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('No authenticated user was found.');
    }

    try {
      // Refresh the Firebase ID token before calling the backend.
      final idToken = await user.getIdToken(true);

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Unable to authenticate your account.');
      }

      final response = await http.delete(
        Uri.parse('$_baseUrl/delete-account'),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 90));

      Map<String, dynamic> responseBody = {};

      if (response.body.isNotEmpty) {
        try {
          final decoded = jsonDecode(response.body);

          if (decoded is Map<String, dynamic>) {
            responseBody = decoded;
          }
        } catch (_) {
          responseBody = {};
        }
      }

      if (response.statusCode == 200) {
        return;
      }

      final message = responseBody['message'] ??
          responseBody['error'] ??
          'Account deletion failed. Please try again.';

      throw Exception(message.toString());
    } on FirebaseAuthException catch (e) {
      throw Exception(
        e.message ?? 'Firebase authentication failed.',
      );
    } on http.ClientException {
      throw Exception(
        'Unable to connect to the server. Check your internet connection.',
      );
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        throw Exception(
          'The server took too long to respond. Please try again later.',
        );
      }

      rethrow;
    }
  }
}
