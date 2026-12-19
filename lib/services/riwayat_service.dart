import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/child_profile.dart';
import '../models/riwayat_model.dart';
import '../utils/uuid.dart';
import 'active_child_store.dart';
import 'backend_status.dart';
import 'supabase_service.dart';

/// Jenis riwayat komunikasi (`communication_events.kind`) per fitur.
enum RiwayatKind {
  simbolKu('symbol_sentence', 'SimbolKu', 'Menyusun kalimat simbol'),
  ekspresiKu('tts_text', 'EkspresiKu', 'Menghasilkan ucapan'),
  captionKu('speech_caption', 'CaptionKu', 'Mendengarkan caption'),
  isyaratKu('sign', 'IsyaratKu', 'Latihan Isyarat');

  final String dbValue;
  final String fitur;
  final String judul;
  const RiwayatKind(this.dbValue, this.fitur, this.judul);

  static RiwayatKind? fromDb(String? value) {
    for (final kind in values) {
      if (kind.dbValue == value) return kind;
    }
    return null;
  }
}

enum SaveStatus {
  saved,
  backendUnavailable,
  notSignedIn,
  guest,
  noActiveChild,
  empty,
  tooLong,
  invalid,
  connection,
  rejected,
  failed,
}

/// Hasil menyimpan riwayat. Pesan sukses hanya untuk [SaveStatus.saved].
class SaveResult {
  final SaveStatus status;
  final String? childName;

  /// Jumlah karakter teks bila [SaveStatus.tooLong].
  final int? length;

  const SaveResult(this.status, {this.childName, this.length});

  bool get isSaved => status == SaveStatus.saved;

  String get message => switch (status) {
        SaveStatus.saved => childName == null || childName!.isEmpty
            ? 'Tersimpan ke Riwayat.'
            : 'Tersimpan ke Riwayat $childName.',
        SaveStatus.backendUnavailable =>
          'Tidak tersimpan: layanan belum tersedia.',
        SaveStatus.notSignedIn =>
          'Tidak tersimpan: silakan masuk dengan akun terlebih dahulu.',
        SaveStatus.guest => 'Tidak tersimpan: mode tamu tidak menyimpan '
            'riwayat. Masuk dengan akun terdaftar untuk menyimpan.',
        SaveStatus.noActiveChild =>
          'Tidak tersimpan: belum ada profil anak aktif.',
        SaveStatus.empty => 'Tidak tersimpan: teks masih kosong.',
        SaveStatus.tooLong => 'Tidak tersimpan: teks terlalu panjang '
            '(${length ?? '-'} karakter, maksimal '
            '${RiwayatService.maxTextLength}). Teks tidak dipotong; '
            'persingkat dulu lalu simpan lagi.',
        SaveStatus.invalid => 'Tidak tersimpan: data tidak valid.',
        SaveStatus.connection =>
          'Tidak tersimpan: periksa koneksi internet, lalu coba lagi.',
        SaveStatus.rejected => 'Tidak tersimpan: profil anak aktif tidak '
            'dapat diakses. Pilih ulang profil anak di menu Profil.',
        SaveStatus.failed => 'Tidak tersimpan. Coba lagi.',
      };
}

enum RiwayatLoadStatus {
  ok,
  backendUnavailable,
  notSignedIn,
  guest,
  noActiveChild,
  failed,
}

class RiwayatLoadResult {
  final RiwayatLoadStatus status;
  final List<RiwayatModel> items;

  /// True bila salah satu tabel mencapai [RiwayatService.loadLimit]: yang
  /// tampil hanya riwayat terbaru. Data lama tidak dihapus.
  final bool truncated;
  final ChildProfile? child;
  final String? message;

  const RiwayatLoadResult(
    this.status, {
    this.items = const [],
    this.truncated = false,
    this.child,
    this.message,
  });
}

class RiwayatException implements Exception {
  final String message;
  const RiwayatException(this.message);

  @override
  String toString() => message;
}

/// Riwayat anak aktif: `communication_events` dan `quiz_attempts`.
///
/// Aturan tulis (`DATABASE_IMPLEMENTATION_PLAN.md`): `id` dibuat klien, tidak
/// mengirim `created_at`, `occurred_at` dalam UTC, dan pengiriman ulang memakai
/// upsert `ignoreDuplicates` dengan `id` yang sama sehingga tidak dobel.
class RiwayatService {
  static final RiwayatService _instance = RiwayatService._internal();
  factory RiwayatService() => _instance;
  RiwayatService._internal();

  /// Batas `communication_events.text_content` di database.
  static const int maxTextLength = 5000;

  /// Batas baris yang dimuat per tabel. Hanya batas tampilan.
  static const int loadLimit = 200;

  static const Duration requestTimeout = Duration(seconds: 15);
  static const Set<String> signModes = {'SIBI', 'BISINDO'};

  final ActiveChildStore _store = const ActiveChildStore();

  /// Waktu untuk kolom `timestamptz`: selalu UTC dengan penanda zona waktu.
  static String toDbTime(DateTime time) => time.toUtc().toIso8601String();

  /// Waktu dari database ke zona waktu perangkat.
  static DateTime fromDbTime(String value) => DateTime.parse(value).toLocal();

  /// Skor IngatKu 0–100, dibulatkan ke bilangan bulat.
  static int quizScore(int correctAnswers, int totalQuestions) =>
      (correctAnswers / totalQuestions * 100).round().clamp(0, 100);

  Future<SaveResult> saveEvent({
    required RiwayatKind kind,
    required String text,
    String? signMode,
    String? id,
    DateTime? occurredAt,
  }) async {
    final content = text.trim();
    if (content.isEmpty) return const SaveResult(SaveStatus.empty);
    final length = content.runes.length;
    if (length > maxTextLength) {
      return SaveResult(SaveStatus.tooLong, length: length);
    }
    if (signMode != null &&
        (kind != RiwayatKind.isyaratKu || !signModes.contains(signMode))) {
      return const SaveResult(SaveStatus.invalid);
    }

    final (child, problem) = await _activeChild();
    if (problem != null) return problem;

    return _send(RiwayatSource.communicationEvents, child!, {
      'id': id ?? newUuidV4(),
      'child_id': child.id,
      'kind': kind.dbValue,
      'text_content': content,
      if (signMode != null) 'sign_mode': signMode,
      'occurred_at': toDbTime(occurredAt ?? DateTime.now()),
    });
  }

  /// Menyimpan hasil kuis IngatKu sebagai angka. [id] sebaiknya sama untuk
  /// satu hasil kuis, supaya tombol simpan yang diketuk ulang tidak dobel.
  Future<SaveResult> saveQuizAttempt({
    required int correctAnswers,
    required int totalQuestions,
    String? id,
    DateTime? occurredAt,
  }) async {
    if (totalQuestions <= 0 ||
        correctAnswers < 0 ||
        correctAnswers > totalQuestions) {
      return const SaveResult(SaveStatus.invalid);
    }

    final (child, problem) = await _activeChild();
    if (problem != null) return problem;

    return _send(RiwayatSource.quizAttempts, child!, {
      'id': id ?? newUuidV4(),
      'child_id': child.id,
      'score': quizScore(correctAnswers, totalQuestions),
      'total_questions': totalQuestions,
      'occurred_at': toDbTime(occurredAt ?? DateTime.now()),
    });
  }

  Future<(ChildProfile?, SaveResult?)> _activeChild() async {
    if (!BackendStatus.isSupabaseAvailable) {
      return (null, const SaveResult(SaveStatus.backendUnavailable));
    }
    final user = SupabaseService().currentUser;
    if (user == null) return (null, const SaveResult(SaveStatus.notSignedIn));
    if (user.isAnonymous) return (null, const SaveResult(SaveStatus.guest));
    final child = await _store.get(user.id);
    if (child == null) {
      return (null, const SaveResult(SaveStatus.noActiveChild));
    }
    return (child, null);
  }

  /// Satu kali kirim ulang dengan `id` yang sama bila koneksi putus. Aman
  /// karena baris yang sudah ada diabaikan (ON CONFLICT DO NOTHING).
  Future<SaveResult> _send(
    RiwayatSource source,
    ChildProfile child,
    Map<String, Object> row,
  ) async {
    for (var attempt = 1;; attempt++) {
      try {
        await SupabaseService()
            .client
            .from(source.table)
            .upsert(row, onConflict: 'id', ignoreDuplicates: true)
            .retry(enabled: false, requestTimeout: requestTimeout);
        return SaveResult(SaveStatus.saved, childName: child.displayName);
      } on PostgrestException catch (e) {
        return SaveResult(switch (e.code) {
          '42501' || '23503' => SaveStatus.rejected,
          '23514' || '22P02' => SaveStatus.invalid,
          _ => SaveStatus.failed,
        });
      } on AuthException {
        return const SaveResult(SaveStatus.rejected);
      } catch (_) {
        if (attempt >= 2) return const SaveResult(SaveStatus.connection);
      }
    }
  }

  Future<RiwayatLoadResult> loadRiwayat() async {
    if (!BackendStatus.isSupabaseAvailable) {
      return const RiwayatLoadResult(RiwayatLoadStatus.backendUnavailable);
    }
    final user = SupabaseService().currentUser;
    if (user == null) {
      return const RiwayatLoadResult(RiwayatLoadStatus.notSignedIn);
    }
    if (user.isAnonymous) return const RiwayatLoadResult(RiwayatLoadStatus.guest);
    final child = await _store.get(user.id);
    if (child == null) {
      return const RiwayatLoadResult(RiwayatLoadStatus.noActiveChild);
    }

    try {
      final client = SupabaseService().client;
      final results = await Future.wait([
        client
            .from(RiwayatSource.communicationEvents.table)
            .select('id, child_id, kind, text_content, sign_mode, occurred_at')
            .eq('child_id', child.id)
            .order('occurred_at', ascending: false)
            .limit(loadLimit)
            .retry(enabled: false, requestTimeout: requestTimeout),
        client
            .from(RiwayatSource.quizAttempts.table)
            .select('id, child_id, score, total_questions, occurred_at')
            .eq('child_id', child.id)
            .order('occurred_at', ascending: false)
            .limit(loadLimit)
            .retry(enabled: false, requestTimeout: requestTimeout),
      ]);
      final events = results[0].map(_fromEvent).toList();
      final quizzes = results[1].map(_fromQuiz).toList();

      // Bila satu tabel terpotong, baris tabel lain yang lebih tua dari baris
      // tertua tabel itu juga disembunyikan, supaya daftar benar-benar
      // "riwayat terbaru" tanpa celah.
      DateTime? cutoff;
      for (final list in [events, quizzes]) {
        if (list.length >= loadLimit) {
          final oldest = list
              .map((item) => item.occurredAt)
              .reduce((a, b) => a.isBefore(b) ? a : b);
          if (cutoff == null || oldest.isAfter(cutoff)) cutoff = oldest;
        }
      }
      final items = [...events, ...quizzes]
          .where((item) => cutoff == null || !item.occurredAt.isBefore(cutoff))
          .toList()
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

      return RiwayatLoadResult(
        RiwayatLoadStatus.ok,
        items: items,
        truncated: cutoff != null,
        child: child,
      );
    } on PostgrestException {
      return RiwayatLoadResult(
        RiwayatLoadStatus.failed,
        child: child,
        message: 'Server menolak permintaan. Coba lagi nanti.',
      );
    } catch (_) {
      return RiwayatLoadResult(
        RiwayatLoadStatus.failed,
        child: child,
        message: 'Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }

  RiwayatModel _fromEvent(Map<String, dynamic> row) {
    final kind = RiwayatKind.fromDb(row['kind'] as String?);
    final signMode = row['sign_mode'] as String?;
    return RiwayatModel(
      id: row['id'] as String,
      childId: row['child_id'] as String,
      source: RiwayatSource.communicationEvents,
      fitur: kind?.fitur ?? 'Lainnya',
      judul: kind?.judul ?? 'Aktivitas',
      deskripsi: row['text_content'] as String?,
      detail: signMode == null ? null : {'mode_isyarat': signMode},
      status: 'Selesai',
      occurredAt: fromDbTime(row['occurred_at'] as String),
    );
  }

  RiwayatModel _fromQuiz(Map<String, dynamic> row) {
    final score = row['score'];
    final total = row['total_questions'];
    return RiwayatModel(
      id: row['id'] as String,
      childId: row['child_id'] as String,
      source: RiwayatSource.quizAttempts,
      fitur: 'IngatKu',
      judul: 'Menyelesaikan kuis',
      deskripsi: 'Skor $score dari 100 ($total soal)',
      detail: {'skor': score, 'jumlah_soal': total},
      status: 'Selesai',
      occurredAt: fromDbTime(row['occurred_at'] as String),
    );
  }

  /// Menghapus satu riwayat. Berhasil hanya bila server benar-benar menghapus
  /// satu baris (RLS mengembalikan 0 baris tanpa error bila tidak diizinkan).
  Future<void> deleteRiwayat(RiwayatModel item) async {
    final user = SupabaseService().currentUser;
    if (!BackendStatus.isSupabaseAvailable ||
        user == null ||
        user.isAnonymous) {
      throw const RiwayatException(
        'Riwayat tidak dapat dihapus: masuk dengan akun terdaftar.',
      );
    }
    final List<dynamic> deleted;
    try {
      deleted = await SupabaseService()
          .client
          .from(item.source.table)
          .delete()
          .eq('id', item.id)
          .select('id')
          .retry(enabled: false, requestTimeout: requestTimeout);
    } on PostgrestException {
      throw const RiwayatException('Riwayat gagal dihapus. Coba lagi.');
    } catch (_) {
      throw const RiwayatException(
        'Riwayat gagal dihapus. Periksa koneksi internet.',
      );
    }
    if (deleted.isEmpty) {
      throw const RiwayatException(
        'Riwayat tidak terhapus: data tidak ditemukan atau akun ini tidak '
        'diizinkan menghapusnya.',
      );
    }
  }
}
