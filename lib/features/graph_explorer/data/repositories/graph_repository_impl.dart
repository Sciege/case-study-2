import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/graph_node.dart';
import '../../domain/entities/patient.dart';
import '../../domain/repositories/graph_repository.dart';
import '../datasources/graph_remote_data_source.dart';

class GraphRepositoryImpl implements GraphRepository {
  final GraphRemoteDataSource remoteDataSource;

  GraphRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, List<GraphNode>>> getNodes() async {
    try {
      final remoteNodes = await remoteDataSource.getNodes();
      return Right(remoteNodes);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<GraphNode>>> getNodesByLabel(String label) async {
    try {
      final remoteNodes = await remoteDataSource.getNodesByLabel(label);
      return Right(remoteNodes);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> getDatabaseStats() async {
    try {
      final stats = await remoteDataSource.getDatabaseStats();
      return Right(stats);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<Patient>>> getPatients() async {
    try {
      final patients = await remoteDataSource.getPatients();
      return Right(patients);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addPatient(String name, String location) async {
    try {
      await remoteDataSource.addPatient(name, location);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> updatePatient({
    required String id, 
    required String name, 
    required String location,
  }) async {
    try {
      await remoteDataSource.updatePatient(
        id: id,
        name: name,
        location: location,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deletePatient(String id) async {
    try {
      await remoteDataSource.deletePatient(id);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  // --- WOW FEATURES ---

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> getRelationships() async {
    try {
      final rels = await remoteDataSource.getRelationships();
      return Right(rels);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addLocation({
    required String name, 
    required int population, 
    required int households, 
    required String category, 
    required String regionName,
  }) async {
    try {
      await remoteDataSource.addLocation(
        name: name,
        population: population,
        households: households,
        category: category,
        regionName: regionName,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> updateLocation({
    required String id, 
    required String name, 
    required int population, 
    required int households,
  }) async {
    try {
      await remoteDataSource.updateLocation(
        id: id,
        name: name,
        population: population,
        households: households,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteNode(String id) async {
    try {
      await remoteDataSource.deleteNode(id);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addConnection(String fromName, String toName) async {
    try {
      await remoteDataSource.addConnection(fromName, toName);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteConnection(String fromName, String toName) async {
    try {
      await remoteDataSource.deleteConnection(fromName, toName);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> seedTransitNetwork() async {
    try {
      await remoteDataSource.seedTransitNetwork();
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> resetDatabase() async {
    try {
      await remoteDataSource.resetDatabase();
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
