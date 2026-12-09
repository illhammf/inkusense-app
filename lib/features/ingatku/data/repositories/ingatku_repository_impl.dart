
import '../../domain/entities/ingatku_entity.dart';
import '../../domain/repositories/ingatku_repository_interface.dart';
import '../datasources/ingatku_local_datasource.dart';
import '../datasources/ingatku_remote_datasource.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class IngatkuRepositoryImpl implements IngatkuRepositoryInterface {
  final IngatkuRemoteDataSource? remoteDataSource;
  final IngatkuLocalDataSource localDataSource;

  IngatkuRepositoryImpl({
    this.remoteDataSource,
    required this.localDataSource,
  });

  @override
  Future<List<IngatkuEntity>> getSemuaData({
    bool forceRefresh = false,
  }) async {
    // Jika backend tidak tersedia, gunakan cache lokal saja.
    if (remoteDataSource == null) {
      return await localDataSource.getCachedData();
    }

    try {
      final connectivityResult =
          await Connectivity().checkConnectivity();

      final isOnline =
          !connectivityResult.contains(ConnectivityResult.none);

      if (forceRefresh && isOnline) {
        final remoteData = await remoteDataSource!.fetchData();
        await localDataSource.cacheData(remoteData);
        return remoteData;
      }

      final localData = await localDataSource.getCachedData();

      if (localData.isNotEmpty) {
        return localData;
      }

      if (isOnline) {
        final remoteData = await remoteDataSource!.fetchData();
        await localDataSource.cacheData(remoteData);
        return remoteData;
      }

      return [];
    } catch (e) {
      // Jika remote gagal, gunakan cache lokal.
      final localData = await localDataSource.getCachedData();

      if (localData.isNotEmpty) {
        return localData;
      }

      rethrow;
    }
  }
}
