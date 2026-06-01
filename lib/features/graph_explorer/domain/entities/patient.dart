import 'package:equatable/equatable.dart';

class Patient extends Equatable {
  final String id;
  final String name;
  final String location;
  final int impact; // The total population at risk

  const Patient({
    required this.id,
    required this.name,
    required this.location,
    required this.impact,
  });

  @override
  List<Object?> get props => [id, name, location, impact];
}
