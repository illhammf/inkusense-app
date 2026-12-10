// `http` adalah dependency bawaan supabase_flutter.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inkusense/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const testEmail = 'anak@contoh.invalid';
const testPassword = 'rahasia-Uji-123';

String _jwt() {
  String part(Map<String, Object> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
  return '${part({'alg': 'HS256'})}.${part({'sub': 'u1', 'exp': exp})}.sig';
}

/// Server Supabase palsu. SDK-nya asli; hanya lapisan HTTP yang diganti,
/// sehingga tidak ada data yang keluar ke jaringan.
class FakeAuthServer extends http.BaseClient {
  final paths = <String>[];
  bool rejectLogin = false;
  bool logoutOffline = false;
  bool deleteAccountFails = false;

  /// Bila diisi, permintaan login ditahan sampai completer selesai.
  Completer<void>? holdLogin;

  int get loginRequests => paths.where((p) => p.endsWith('/token')).length;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    paths.add(path);

    if (path.endsWith('/token')) {
      await holdLogin?.future;
      if (rejectLogin) {
        return _json(request, 400, {
          'code': 'invalid_credentials',
          'error_code': 'invalid_credentials',
          'msg': 'Invalid login credentials',
        });
      }
      return _json(request, 200, {
        'access_token': _jwt(),
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'refresh-palsu',
        'user': {
          'id': 'u1',
          'aud': 'authenticated',
          'email': testEmail,
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': <String, Object>{},
          'user_metadata': {'full_name': 'Anak Uji'},
        },
      });
    }

    if (path.endsWith('/logout')) {
      if (logoutOffline) throw http.ClientException('tidak ada jaringan');
      return _json(request, 204, null);
    }

    if (deleteAccountFails && path.endsWith('/rpc/delete_user_account')) {
      return _json(request, 404, {'code': 'PGRST202', 'message': 'fungsi tidak ada'});
    }

    return _json(request, 200, <Object>[]);
  }

  http.StreamedResponse _json(
    http.BaseRequest request,
    int status,
    Object? body,
  ) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(body == null ? '' : jsonEncode(body))),
        status,
        request: request,
        headers: {'content-type': 'application/json'},
      );
}

Future<void> startSupabase(FakeAuthServer server) async {
  SupabaseService.resetForTesting();
  await SupabaseService.initialize(
    url: 'https://contoh.supabase.invalid',
    anonKey: 'sb_publishable_palsu',
    initializer: (url, anonKey) async {
      await Supabase.initialize(
        url: url,
        publishableKey: anonKey,
        httpClient: server,
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
        ),
      );
    },
  );
}

Future<void> stopSupabase() async {
  await Supabase.instance.dispose();
  SupabaseService.resetForTesting();
}

/// Peringatan tata letak yang tidak terkait autentikasi: overflow (font test
/// lebih lebar dari font asli) dan ListTile di dalam DecoratedBox (ProfileScreen).
/// Error lain tetap menggagalkan test.
Future<void> ignoringLayoutNoise(Future<void> Function() body) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    final message = details.exceptionAsString();
    if (!message.contains('overflowed') &&
        !message.contains('ListTile background color')) {
      original?.call(details);
    }
  };
  try {
    await body();
  } finally {
    FlutterError.onError = original;
  }
}

/// Plugin Google Sign-In tidak tersedia di `flutter test`.
void mockGoogleSignIn(WidgetTester tester, {bool signOutFails = false}) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/google_sign_in'),
    (call) async {
      if (signOutFails && call.method == 'signOut') {
        throw PlatformException(code: 'sign_out_failed');
      }
      return null;
    },
  );
}

void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1350, 2800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Sebagian Future milik SDK dibuat di luar zona waktu palsu `testWidgets`,
/// jadi event loop asli perlu diberi giliran sebelum menunggu animasi selesai.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}
