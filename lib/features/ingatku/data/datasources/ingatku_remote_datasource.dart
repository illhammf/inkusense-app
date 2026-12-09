import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/ingatku_model.dart';

abstract class IngatkuRemoteDataSource {
  Future<List<IngatkuModel>> fetchData();
}

class IngatkuRemoteDataSourceImpl implements IngatkuRemoteDataSource {
  final SupabaseClient supabaseClient;

  IngatkuRemoteDataSourceImpl({required this.supabaseClient});

  @override
  Future<List<IngatkuModel>> fetchData() async {
    final response = await supabaseClient.from('ingatku_data').select().order('id', ascending: true);
    
    return (response as List).map((e) => IngatkuModel.fromJson(e)).toList();
  }
}
