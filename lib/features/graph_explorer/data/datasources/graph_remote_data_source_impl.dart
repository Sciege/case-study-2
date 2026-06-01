import 'package:dart_neo4j/dart_neo4j.dart';
import '../../../../core/neo4j/neo4j_client.dart';
import '../models/node_model.dart';
import '../models/patient_model.dart';
import 'graph_remote_data_source.dart';

class GraphRemoteDataSourceImpl implements GraphRemoteDataSource {
  final Neo4jClient client;

  GraphRemoteDataSourceImpl({required this.client});

  @override
  Future<List<NodeModel>> getNodes() async {
    final records = await client.fetch('MATCH (n) RETURN n LIMIT 150');
    return records
        .map((record) => NodeModel.fromNeo4j(record.get('n') as Node))
        .toList();
  }

  @override
  Future<List<NodeModel>> getNodesByLabel(String label) async {
    final records = await client.fetch('MATCH (n:`$label`) RETURN n LIMIT 150');
    return records
        .map((record) => NodeModel.fromNeo4j(record.get('n') as Node))
        .toList();
  }

  @override
  Future<Map<String, dynamic>> getDatabaseStats() async {
    final nodeCount = await client.fetch('MATCH (n) RETURN count(n) as count');
    final relCount = await client.fetch('MATCH ()-[r]->() RETURN count(r) as count');
    final labels = await client.fetch('CALL db.labels() YIELD label RETURN label');

    return {
      'database': 'neo4j',
      'nodes': nodeCount.first.get('count'),
      'relationships': relCount.first.get('count'),
      'labels': labels.map((r) => r.get('label').toString()).toList(),
    };
  }

  @override
  Future<List<PatientModel>> getPatients() async {
    final records = await client.fetch('MATCH (p:Patient) RETURN p');
    
    List<PatientModel> patients = [];
    for (var record in records) {
      final node = record.get('p') as Node;
      final locationName = node.properties['location'];
      
      // Calculate impact using 2-hop CONNECTED_TO traversal (secondary contacts risk mapping)
      final impactRecord = await client.fetch(
        r'MATCH (l:Location {name: $loc})-[:CONNECTED_TO*0..2]-(affected:Location) '
        r'RETURN sum(coalesce(toInteger(affected.population), 0)) as impact',
        parameters: {'loc': locationName}
      );
      
      final impact = impactRecord.first.get('impact') as int? ?? 0;
      patients.add(PatientModel.fromNeo4j(node, impact));
    }
    return patients;
  }

  @override
  Future<void> addPatient(String name, String location) async {
    // Create patient and link to Location node in graph via DETECTED_AT relationship
    await client.fetch(
      r'MATCH (l:Location {name: $location}) '
      r'CREATE (p:Patient {name: $name, location: $location})-[:DETECTED_AT]->(l)',
      parameters: {'name': name, 'location': location}
    );
  }

  @override
  Future<void> updatePatient({
    required String id, 
    required String name, 
    required String location,
  }) async {
    await client.fetch(
      r'MATCH (p:Patient) WHERE elementId(p) = $id '
      r'SET p.name = $name, p.location = $location '
      r'WITH p '
      r'OPTIONAL MATCH (p)-[r:DETECTED_AT]->() '
      r'DELETE r '
      r'WITH p '
      r'MATCH (l:Location {name: $location}) '
      r'CREATE (p)-[:DETECTED_AT]->(l)',
      parameters: {'id': id, 'name': name, 'location': location}
    );
  }

  @override
  Future<void> deletePatient(String id) async {
    await client.fetch(
      r'MATCH (p:Patient) WHERE elementId(p) = $id DETACH DELETE p',
      parameters: {'id': id}
    );
  }

  // --- WOW FEATURE IMPLEMENTATIONS ---

  @override
  Future<List<Map<String, dynamic>>> getRelationships() async {
    final records = await client.fetch(
      'MATCH (a)-[r]->(b) RETURN elementId(a) as startId, elementId(b) as endId, type(r) as type, a.name as fromName, b.name as toName'
    );
    return records.map((record) => <String, dynamic>{
      'startId': record.get('startId') as String,
      'endId': record.get('endId') as String,
      'type': record.get('type') as String,
      'from': record.get('fromName') as String?,
      'to': record.get('toName') as String?,
    }).toList();
  }

  @override
  Future<void> addLocation({
    required String name, 
    required int population, 
    required int households, 
    required String category, 
    required String regionName,
  }) async {
    await client.fetch(
      r'MERGE (r:Region {name: $regionName}) '
      r'CREATE (l:Location {name: $name, population: $population, households: $households, category: $category}) '
      r'CREATE (l)-[:BELONGS_TO]->(r)',
      parameters: {
        'regionName': regionName,
        'name': name,
        'population': population,
        'households': households,
        'category': category,
      }
    );
  }

  @override
  Future<void> updateLocation({
    required String id, 
    required String name, 
    required int population, 
    required int households,
  }) async {
    await client.fetch(
      r'MATCH (l:Location) WHERE elementId(l) = $id '
      r'SET l.name = $name, l.population = $population, l.households = $households',
      parameters: {
        'id': id,
        'name': name,
        'population': population,
        'households': households,
      }
    );
  }

  @override
  Future<void> deleteNode(String id) async {
    await client.fetch(
      r'MATCH (n) WHERE elementId(n) = $id DETACH DELETE n',
      parameters: {'id': id}
    );
  }

  @override
  Future<void> addConnection(String fromName, String toName) async {
    await client.fetch(
      r'MATCH (a:Location {name: $fromName}), (b:Location {name: $toName}) '
      r'MERGE (a)-[:CONNECTED_TO]->(b) '
      r'MERGE (b)-[:CONNECTED_TO]->(a)', // Seeding bidirectional transit pathways
      parameters: {'fromName': fromName, 'toName': toName}
    );
  }

  @override
  Future<void> deleteConnection(String fromName, String toName) async {
    await client.fetch(
      r'MATCH (a:Location {name: $fromName})-[r:CONNECTED_TO]-(b:Location {name: $toName}) '
      r'DELETE r',
      parameters: {'fromName': fromName, 'toName': toName}
    );
  }

  @override
  Future<void> seedTransitNetwork() async {
    // Generate Metro Manila Core Outbreak transit pathways
    await client.fetch(
      r'UNWIND ['
      r'  {from: "City of Manila", to: "Quezon City"},'
      r'  {from: "City of Manila", to: "City of Mandaluyong"},'
      r'  {from: "City of Manila", to: "City of Pasay"},'
      r'  {from: "City of Manila", to: "City of Makati"},'
      r'  {from: "City of Manila", to: "City of Caloocan"},'
      r'  {from: "City of Mandaluyong", to: "City of Pasig"},'
      r'  {from: "City of Mandaluyong", to: "City of San Juan"},'
      r'  {from: "City of Mandaluyong", to: "City of Makati"},'
      r'  {from: "City of Pasig", to: "City of Marikina"},'
      r'  {from: "City of Pasig", to: "City of Taguig"},'
      r'  {from: "City of Makati", to: "City of Pasay"},'
      r'  {from: "City of Makati", to: "City of Taguig"},'
      r'  {from: "Quezon City", to: "City of Marikina"},'
      r'  {from: "Quezon City", to: "City of Caloocan"},'
      r'  {from: "Quezon City", to: "City of Valenzuela"}'
      r'] as pair '
      r'MATCH (a:Location {name: pair.from}), (b:Location {name: pair.to}) '
      r'MERGE (a)-[:CONNECTED_TO]->(b) '
      r'MERGE (b)-[:CONNECTED_TO]->(a)'
    );
  }

  @override
  Future<void> resetDatabase() async {
    // Safely remove patients and connection links to return outbreak simulator to clean state
    await client.fetch('MATCH (p:Patient) DETACH DELETE p');
    await client.fetch('MATCH ()-[r:CONNECTED_TO]->() DELETE r');
  }
}
