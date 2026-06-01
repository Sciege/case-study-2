import 'package:equatable/equatable.dart';

class GraphNode extends Equatable {
  final String id;
  final List<String> labels;
  final Map<String, dynamic> properties;

  const GraphNode({
    required this.id,
    required this.labels,
    required this.properties,
  });

  @override
  List<Object?> get props => [id, labels, properties];
}
