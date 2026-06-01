import '../models/node_model.dart';
import '../models/patient_model.dart';

abstract class GraphRemoteDataSource {
  Future<List<NodeModel>> getNodes();
  Future<List<NodeModel>> getNodesByLabel(String label);
  Future<Map<String, dynamic>> getDatabaseStats();
  
  // Patients
  Future<List<PatientModel>> getPatients();
  Future<void> addPatient(String name, String location);
  Future<void> updatePatient({
    required String id, 
    required String name, 
    required String location,
  });
  Future<void> deletePatient(String id);

  // New Case Study Wow features:
  Future<List<Map<String, dynamic>>> getRelationships();
  Future<void> addLocation({
    required String name, 
    required int population, 
    required int households, 
    required String category, 
    required String regionName,
  });
  Future<void> updateLocation({
    required String id, 
    required String name, 
    required int population, 
    required int households,
  });
  Future<void> deleteNode(String id);
  
  Future<void> addConnection(String fromName, String toName);
  Future<void> deleteConnection(String fromName, String toName);
  
  Future<void> seedTransitNetwork();
  Future<void> resetDatabase();
}
