import 'package:dart_neo4j/dart_neo4j.dart';

class Neo4jClient {
  Neo4jDriver? _driver;

  Future<void> connect({
    required String uri,
    required String username,
    required String password,
  }) async {
    try {
      await close();
      _driver = Neo4jDriver.create(uri, auth: BasicAuth(username, password));
      await _driver!.verifyConnectivity();
    } catch (e) {
      _driver = null;
      rethrow;
    }
  }

  Future<List<Record>> fetch(String cypher, {Map<String, dynamic>? parameters}) async {
    if (_driver == null) throw Exception('Database not connected');
    final session = _driver!.session();
    try {
      return await session.executeRead((tx) async {
        final result = await tx.run(cypher, parameters ?? {});
        return await result.list();
      });
    } finally {
      await session.close();
    }
  }

  Future<void> close() async {
    if (_driver != null) {
      await _driver!.close();
      _driver = null;
    }
  }

  bool get isConnected => _driver != null;
}
