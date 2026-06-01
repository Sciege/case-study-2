import 'package:dart_neo4j/dart_neo4j.dart';

void main() async {
  final driver = Neo4jDriver.create('bolt://127.0.0.1:7687', auth: BasicAuth('neo4j', 'Password123'));
  try {
    await driver.verifyConnectivity();
    final session = driver.session();
    
    // Fetch Region node
    final result = await session.executeRead((tx) async {
      final res = await tx.run('MATCH (r:Region) RETURN r LIMIT 1');
      return await res.list();
    });
    if (result.isNotEmpty) {
      final node = result.first.get('r') as Node;
      print("Region properties: ${node.properties}");
    } else {
      print("No Region nodes found.");
    }
    
    await session.close();
  } catch (e) {
    print("Error: $e");
  } finally {
    await driver.close();
  }
}
