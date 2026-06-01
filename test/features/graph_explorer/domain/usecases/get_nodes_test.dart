import 'package:case_study_test/features/graph_explorer/domain/entities/graph_node.dart';
import 'package:case_study_test/features/graph_explorer/domain/repositories/graph_repository.dart';
import 'package:case_study_test/features/graph_explorer/domain/usecases/get_nodes.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// 1. Create a Mock Repository
class MockGraphRepository extends Mock implements GraphRepository {}

void main() {
  late GetNodes usecase;
  late MockGraphRepository mockRepository;

  setUp(() {
    mockRepository = MockGraphRepository();
    usecase = GetNodes(mockRepository);
  });

  const tNodes = [
    GraphNode(id: '1', labels: ['City'], properties: {'name': 'Iligan'}),
  ];

  test(
    'should get nodes from the repository',
    () async {
      // 2. Arrange: Set up the mock to return success
      when(() => mockRepository.getNodes())
          .thenAnswer((_) async => const Right(tNodes));

      // 3. Act: Call the use case
      final result = await usecase.execute();

      // 4. Assert: Check the result
      expect(result, const Right(tNodes));
      verify(() => mockRepository.getNodes());
      verifyNoMoreInteractions(mockRepository);
    },
  );
}
