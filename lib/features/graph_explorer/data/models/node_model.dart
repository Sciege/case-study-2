import 'package:dart_neo4j/dart_neo4j.dart';
import '../../domain/entities/graph_node.dart';

class NodeModel extends GraphNode {
  const NodeModel({
    required super.id,
    required super.labels,
    required super.properties,
  });

  factory NodeModel.fromNeo4j(Node node) {
    return NodeModel(
      id: node.elementId ?? '',
      labels: node.labels,
      properties: node.properties,
    );
  }
}
