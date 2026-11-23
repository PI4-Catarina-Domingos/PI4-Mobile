import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'app.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/data/auth_api.dart';
import 'features/auth/data/secure_session_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const apiUrl = String.fromEnvironment(
    'PI4_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3001',
  );
  runApp(
    Pi4MobileApp(
      controller: AuthController(
        gateway: AuthApi(client: http.Client(), baseUri: Uri.parse(apiUrl)),
        store: SecureSessionStore(),
      ),
    ),
  );
}
