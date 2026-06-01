import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/graph_node.dart';
import '../entities/patient.dart';

abstract class GraphRepository {
  Future<Either<Failure, List<GraphNode>>> getNodes();
  Future<Either<Failure, List<GraphNode>>> getNodesByLabel(String label);
  Future<Either<Failure, Map<String, dynamic>>> getDatabaseStats();
  
  // Patient Management
  Future<Either<Failure, List<Patient>>> getPatients();
  Future<Either<Failure, void>> addPatient(String name, String location);
  Future<Either<Failure, void>> updatePatient({
    required String id, 
    required String name, 
    required String location,
  });
  Future<Either<Failure, void>> deletePatient(String id);

  // New Case Study Wow features:
  Future<Either<Failure, List<Map<String, dynamic>>>> getRelationships();
  Future<Either<Failure, void>> addLocation({
    required String name, 
    required int population, 
    required int households, 
    required String category, 
    required String regionName,
  });
  Future<Either<Failure, void>> updateLocation({
    required String id, 
    required String name, 
    required int population, 
    required int households,
  });
  Future<Either<Failure, void>> deleteNode(String id);
  
  Future<Either<Failure, void>> addConnection(String fromName, String toName);
  Future<Either<Failure, void>> deleteConnection(String fromName, String toName);
  
  Future<Either<Failure, void>> seedTransitNetwork();
  Future<Either<Failure, void>> resetDatabase();
}
