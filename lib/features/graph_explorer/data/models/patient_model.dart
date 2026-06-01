import '../../domain/entities/patient.dart';
import 'package:dart_neo4j/dart_neo4j.dart';

class PatientModel extends Patient {
  const PatientModel({
    required super.id,
    required super.name,
    required super.location,
    required super.impact,
  });

  factory PatientModel.fromNeo4j(Node node, int impact) {
    return PatientModel(
      id: node.elementId ?? '',
      name: node.properties['name'] ?? 'Unknown',
      location: node.properties['location'] ?? 'Unknown',
      impact: impact,
    );
  }
}
