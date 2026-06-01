import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/graph_node.dart';
import '../repositories/graph_repository.dart';

class GetLocations {
  final GraphRepository repository;

  GetLocations(this.repository);

  Future<Either<Failure, List<GraphNode>>> execute() async {
    // We can pass a specific label or query here in the future
    return await repository.getNodesByLabel('Location');
  }
}
