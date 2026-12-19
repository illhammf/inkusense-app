import '../models/child_profile.dart';
import 'active_child_store.dart';
import 'backend_status.dart';
import 'child_profile_service.dart';
import 'supabase_service.dart';

enum ChildGateMode {
  /// Tepat setelah login/daftar: bila ada lebih dari satu anak, pilihan
  /// ditampilkan.
  afterLogin,

  /// Aplikasi dibuka dengan sesi tersimpan: anak aktif yang tersimpan langsung
  /// dipakai, lalu diperiksa di latar belakang.
  appStart,
}

sealed class ChildGateOutcome {
  const ChildGateOutcome();
}

class GoHome extends ChildGateOutcome {
  final ChildProfile? active;

  /// Pesan untuk pengguna, misalnya daftar anak gagal dimuat.
  final String? notice;

  /// Hasil pemeriksaan latar belakang: daftar anak terbaru bila anak aktif
  /// ternyata tidak ada lagi (pilihan sudah dihapus), atau `null` bila anak
  /// aktif masih sah atau pemeriksaan gagal.
  final Future<List<ChildProfile>?>? backgroundCheck;

  const GoHome({this.active, this.notice, this.backgroundCheck});
}

class ShowCreate extends ChildGateOutcome {
  final List<ChildProfile> known;
  const ShowCreate(this.known);
}

class ShowPicker extends ChildGateOutcome {
  final List<ChildProfile> children;
  final ChildProfile? current;
  const ShowPicker(this.children, {this.current});
}

/// Menentukan layar sesudah login: buat profil, pilih anak, atau Home.
/// Tidak pernah mengunci pengguna: tamu, backend mati, dan kegagalan memuat
/// selalu berakhir di Home.
class ChildGate {
  final ChildProfileService service;
  final ActiveChildStore store;

  ChildGate({ChildProfileService? service, this.store = const ActiveChildStore()})
      : service = service ?? ChildProfileService();

  static const String loadFailedNotice =
      'Profil anak belum bisa dimuat. Riwayat belum dapat disimpan sampai '
      'profil anak dipilih di menu Profil.';

  Future<ChildGateOutcome> decide(
    ChildGateMode mode, {
    List<ChildProfile>? preloaded,
  }) async {
    final user = SupabaseService().currentUser;
    if (!BackendStatus.isSupabaseAvailable || user == null || user.isAnonymous) {
      return const GoHome();
    }
    final uid = user.id;
    final stored = await store.get(uid);

    if (preloaded == null && mode == ChildGateMode.appStart && stored != null) {
      return GoHome(active: stored, backgroundCheck: validate(uid, stored));
    }

    final List<ChildProfile> children;
    try {
      children = preloaded ?? await service.listChildren();
    } on ChildProfileException {
      // Gagal memuat atau offline: anak aktif yang tersimpan tetap dipakai.
      if (stored != null) return GoHome(active: stored);
      return const GoHome(notice: loadFailedNotice);
    }
    return fromList(uid, children, stored, mode);
  }

  Future<ChildGateOutcome> fromList(
    String uid,
    List<ChildProfile> children,
    ChildProfile? stored,
    ChildGateMode mode,
  ) async {
    ChildProfile? current;
    if (stored != null) {
      current = _find(children, stored.id);
      if (current == null) {
        await store.clear(uid); // anak aktif tidak ada lagi
      } else if (current != stored) {
        await store.set(uid, current); // nama berubah
      }
    }

    if (current != null) {
      if (children.length == 1 || mode == ChildGateMode.appStart) {
        return GoHome(active: current);
      }
      return ShowPicker(children, current: current);
    }
    if (children.length == 1) {
      await store.set(uid, children.first);
      return GoHome(active: children.first);
    }
    // "Nanti saja" diingat per akun: layar buat profil tidak muncul lagi, dan
    // pemilih anak tidak muncul setiap aplikasi dibuka. Setelah login, pemilih
    // tetap ditampilkan bila ada lebih dari satu anak.
    final skipped = await store.isSetupSkipped(uid);
    if (children.isEmpty) {
      return skipped ? const GoHome() : ShowCreate(children);
    }
    if (skipped && mode == ChildGateMode.appStart) return const GoHome();
    return ShowPicker(children);
  }

  /// Memeriksa anak aktif di latar belakang. Bila daftar berhasil dimuat dan
  /// anak itu tidak ada, pilihannya dihapus dan daftar terbaru dikembalikan
  /// supaya alur pemilihan bisa dibuka lagi.
  Future<List<ChildProfile>?> validate(String uid, ChildProfile stored) async {
    final List<ChildProfile> children;
    try {
      children = await service.listChildren();
    } on ChildProfileException {
      return null; // tetap pakai anak tersimpan
    }
    final current = _find(children, stored.id);
    if (current == null) {
      await store.clear(uid);
      return children;
    }
    if (current != stored) await store.set(uid, current);
    return null;
  }

  static ChildProfile? _find(List<ChildProfile> children, String id) {
    for (final child in children) {
      if (child.id == id) return child;
    }
    return null;
  }
}
