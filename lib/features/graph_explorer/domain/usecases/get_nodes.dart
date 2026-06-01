import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/graph_node.dart';
import '../repositories/graph_repository.dart';

class GetNodes {
  final GraphRepository repository;

  GetNodes(this.repository);

  Future<Either<Failure, List<GraphNode>>> execute() async {
    return await repository.getNodes();
  }
}
