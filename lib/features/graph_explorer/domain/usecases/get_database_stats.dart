import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../repositories/graph_repository.dart';

class GetDatabaseStats {
  final GraphRepository repository;

  GetDatabaseStats(this.repository);

  Future<Either<Failure, Map<String, dynamic>>> execute() async {
    return await repository.getDatabaseStats();
  }
}
