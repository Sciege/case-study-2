import 'package:get_it/get_it.dart';
import 'core/neo4j/neo4j_client.dart';
import 'features/graph_explorer/data/datasources/graph_remote_data_source.dart';
import 'features/graph_explorer/data/datasources/graph_remote_data_source_impl.dart';
import 'features/graph_explorer/data/repositories/graph_repository_impl.dart';
import 'features/graph_explorer/domain/repositories/graph_repository.dart';
import 'features/graph_explorer/domain/usecases/get_nodes.dart';
import 'features/graph_explorer/domain/usecases/get_locations.dart';
import 'features/graph_explorer/domain/usecases/get_database_stats.dart';
import 'features/graph_explorer/presentation/providers/graph_provider.dart';

final sl = GetIt.instance; // sl = Service Locator

Future<void> init() async {
  // Features - Graph Explorer
  
  // Provider
  sl.registerFactory(() => GraphProvider(
    getNodesUseCase: sl(),
    getLocationsUseCase: sl(),
    getDatabaseStatsUseCase: sl(),
    repository: sl<GraphRepository>(), // Explicitly provide the type
  ));

  // Use cases
  sl.registerLazySingleton(() => GetNodes(sl()));
  sl.registerLazySingleton(() => GetLocations(sl()));
  sl.registerLazySingleton(() => GetDatabaseStats(sl()));

  // Repository
  sl.registerLazySingleton<GraphRepository>(
    () => GraphRepositoryImpl(remoteDataSource: sl()),
  );

  // Data sources
  sl.registerLazySingleton<GraphRemoteDataSource>(
    () => GraphRemoteDataSourceImpl(client: sl()),
  );

  // Core
  sl.registerLazySingleton(() => Neo4jClient());
}
