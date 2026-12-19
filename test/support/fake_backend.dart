// `http` adalah dependency bawaan supabase_flutter.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:inkusense/services/supabase_service.dart';

import 'fake_auth.dart';

/// Satu permintaan yang diterima server palsu.
class RecordedRequest {
  final String method;
  final String path;
  final Map<String, String> query;
  final Map<String, String> headers;
  final Object? body;

  const RecordedRequest(
    this.method,
    this.path,
    this.query,
    this.headers,
    this.body,
  );

  String get prefer =>
      headers.entries
          .where((e) => e.key.toLowerCase() == 'prefer')
          .map((e) => e.value)
          .firstOrNull ??
      '';

  Map<String, dynamic> get jsonBody => body as Map<String, dynamic>;

  @override
  String toString() => '$method $path $query';
}

enum CreateChildMode {
  ok,

  /// Server menolak: batas 10 anak.
  limit,

  /// Koneksi putus sebelum server menyimpan.
  lostBeforeSaving,

  /// Server sudah menyimpan, tetapi jawabannya tidak sampai.
  lostAfterSaving,
}

/// Server palsu untuk auth, `child_profiles`, RPC `create_child_profile`,
/// `communication_events`, `quiz_attempts`, dan `profiles`.
///
/// SDK Supabase tetap asli; hanya lapisan HTTP yang diganti, sehingga tidak
/// ada data yang keluar ke jaringan.
class FakeBackend extends FakeAuthServer {
  final requests = <RecordedRequest>[];

  // ---- child_profiles ----
  final children = <Map<String, Object>>[];
  bool childrenOffline = false;
  CreateChildMode createMode = CreateChildMode.ok;
  Completer<void>? holdCreate;
  int _createdCount = 0;

  // ---- riwayat ----
  final events = <Map<String, Object?>>[];
  final quizzes = <Map<String, Object?>>[];

  /// Jumlah kiriman riwayat berikutnya yang gagal karena koneksi putus.
  int saveNetworkFailures = 0;

  /// Bila diisi, kiriman riwayat ditolak dengan kode PostgREST ini.
  String? saveErrorCode;
  Completer<void>? holdSave;
  bool riwayatOffline = false;

  /// `false` meniru RLS yang menolak DELETE: 0 baris, tanpa error.
  bool deleteAllowed = true;

  // ---- profiles ----
  bool profileRowMissing = false;

  Iterable<RecordedRequest> to(String method, String table) => requests.where(
        (r) => r.method == method && r.path.endsWith('/$table'),
      );

  int get createRequests =>
      to('POST', 'rpc/create_child_profile').length;

  void addChild(String id, String name) =>
      children.add({'id': id, 'display_name': name});

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final raw = await request.finalize().bytesToString();
    Object? body;
    if (raw.isNotEmpty) {
      try {
        body = jsonDecode(raw);
      } on FormatException {
        body = raw;
      }
    }
    final path = request.url.path;
    requests.add(RecordedRequest(
      request.method,
      path,
      request.url.queryParameters,
      Map.of(request.headers),
      body,
    ));

    if (path.endsWith('/auth/v1/signup')) {
      paths.add(path);
      return _json(request, 200, _anonymousSession());
    }
    if (path.endsWith('/auth/v1/user') && request.method == 'PUT') {
      paths.add(path);
      final data = (body as Map?)?['data'] as Map? ?? const {};
      return _json(request, 200, {
        'id': 'u1',
        'aud': 'authenticated',
        'email': testEmail,
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, Object>{},
        'user_metadata': {'full_name': 'Anak Uji', ...data},
      });
    }
    if (!path.startsWith('/rest/v1/')) return super.send(request);
    paths.add(path);

    final table = path.substring('/rest/v1/'.length);
    switch ((request.method, table)) {
      case ('GET', 'child_profiles'):
        if (childrenOffline) throw http.ClientException('tidak ada jaringan');
        return _json(request, 200, children);
      case ('POST', 'rpc/create_child_profile'):
        return _createChild(request, body as Map<String, dynamic>);
      case ('POST', 'communication_events' || 'quiz_attempts'):
        return _save(request, table, body as Map<String, dynamic>);
      case ('GET', 'communication_events'):
        return _list(request, events);
      case ('GET', 'quiz_attempts'):
        return _list(request, quizzes);
      case ('DELETE', 'communication_events'):
        return _delete(request, events);
      case ('DELETE', 'quiz_attempts'):
        return _delete(request, quizzes);
      case ('PATCH', 'profiles'):
        return _json(
          request,
          200,
          profileRowMissing ? <Object>[] : [{'id': 'u1'}],
        );
    }
    return _json(request, 200, <Object>[]);
  }

  Future<http.StreamedResponse> _createChild(
    http.BaseRequest request,
    Map<String, dynamic> params,
  ) async {
    await holdCreate?.future;
    switch (createMode) {
      case CreateChildMode.limit:
        return _json(request, 400, {
          'code': 'P0001',
          'message': 'Batas 10 profil anak per akun sudah tercapai',
        });
      case CreateChildMode.lostBeforeSaving:
        throw http.ClientException('koneksi putus');
      case CreateChildMode.lostAfterSaving:
      case CreateChildMode.ok:
        final id = 'c-baru-${++_createdCount}';
        addChild(id, params['p_display_name'] as String);
        if (createMode == CreateChildMode.lostAfterSaving) {
          throw http.ClientException('koneksi putus setelah tersimpan');
        }
        return _json(request, 200, id);
    }
  }

  Future<http.StreamedResponse> _save(
    http.BaseRequest request,
    String table,
    Map<String, dynamic> row,
  ) async {
    await holdSave?.future;
    if (saveNetworkFailures > 0) {
      saveNetworkFailures--;
      throw http.ClientException('koneksi putus');
    }
    if (saveErrorCode != null) {
      return _json(request, 403, {
        'code': saveErrorCode,
        'message': 'ditolak',
      });
    }
    final target = table == 'quiz_attempts' ? quizzes : events;
    if (!target.any((r) => r['id'] == row['id'])) target.add(row);
    return _json(request, 201, null);
  }

  http.StreamedResponse _list(
    http.BaseRequest request,
    List<Map<String, Object?>> rows,
  ) {
    if (riwayatOffline) throw http.ClientException('tidak ada jaringan');
    final query = request.url.queryParameters;
    final childId = query['child_id']?.replaceFirst('eq.', '');
    final limit = int.tryParse(query['limit'] ?? '');
    final result = rows.where((r) => r['child_id'] == childId).toList()
      ..sort((a, b) => DateTime.parse(b['occurred_at'] as String)
          .compareTo(DateTime.parse(a['occurred_at'] as String)));
    return _json(
      request,
      200,
      limit == null ? result : result.take(limit).toList(),
    );
  }

  http.StreamedResponse _delete(
    http.BaseRequest request,
    List<Map<String, Object?>> rows,
  ) {
    final id = request.url.queryParameters['id']?.replaceFirst('eq.', '');
    final existed = rows.any((r) => r['id'] == id);
    if (!deleteAllowed || !existed) return _json(request, 200, <Object>[]);
    rows.removeWhere((r) => r['id'] == id);
    return _json(request, 200, [
      {'id': id},
    ]);
  }

  Map<String, Object> _anonymousSession() {
    String part(Map<String, Object> json) =>
        base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return {
      'access_token':
          '${part({'alg': 'HS256'})}.${part({'sub': 'g1', 'exp': exp})}.sig',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh-tamu',
      'user': {
        'id': 'g1',
        'aud': 'authenticated',
        'is_anonymous': true,
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
      },
    };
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

/// Login dengan akun terdaftar `u1` lewat SDK asli.
Future<void> signInRegistered() => SupabaseService()
    .client
    .auth
    .signInWithPassword(email: testEmail, password: testPassword);

/// Masuk sebagai tamu (`g1`, anonim) lewat SDK asli.
Future<void> signInGuest() =>
    SupabaseService().client.auth.signInAnonymously();

/// Baris `communication_events` seperti yang dikembalikan PostgREST.
Map<String, Object?> eventRow(
  String id,
  String childId,
  String occurredAt, {
  String kind = 'tts_text',
  String text = 'halo',
  String? signMode,
}) =>
    {
      'id': id,
      'child_id': childId,
      'kind': kind,
      'text_content': text,
      'sign_mode': signMode,
      'occurred_at': occurredAt,
    };

Map<String, Object?> quizRow(
  String id,
  String childId,
  String occurredAt, {
  int score = 80,
  int total = 5,
}) =>
    {
      'id': id,
      'child_id': childId,
      'score': score,
      'total_questions': total,
      'occurred_at': occurredAt,
    };
