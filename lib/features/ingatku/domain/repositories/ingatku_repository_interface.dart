import '../entities/ingatku_entity.dart';

abstract class IngatkuRepositoryInterface {
  /// Mengambil semua data ingatku, baik dari cache maupun dari remote.
  /// Jika `forceRefresh` true, akan langsung menembak Supabase dan menyimpan cache baru.
  Future<List<IngatkuEntity>> getSemuaData({bool forceRefresh = false});
}
