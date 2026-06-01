import 'package:flutter/material.dart';
import '../../domain/entities/graph_node.dart';
import '../../domain/entities/patient.dart';
import '../../domain/usecases/get_nodes.dart';
import '../../domain/usecases/get_locations.dart';
import '../../domain/usecases/get_database_stats.dart';

class GraphProvider with ChangeNotifier {
  final GetNodes getNodesUseCase;
  final GetLocations getLocationsUseCase;
  final GetDatabaseStats getDatabaseStatsUseCase;
  final dynamic repository; 

  GraphProvider({
    required this.getNodesUseCase,
    required this.getLocationsUseCase,
    required this.getDatabaseStatsUseCase,
    required this.repository,
  });

  List<GraphNode> _nodes = [];
  List<Map<String, dynamic>> _relationships = [];
  List<Patient> _patients = [];
  Map<String, dynamic> _stats = {
    'database': 'neo4j',
    'nodes': '0',
    'relationships': '0',
    'labels': [],
  };
  bool _isLoading = false;
  String? _errorMessage;

  // New features state
  bool _isAuthenticated = false;
  String _searchQuery = '';
  String _selectedRegionFilter = 'All';
  bool _focusActiveOutbreaks = false;

  List<GraphNode> get nodes => _nodes;
  List<Map<String, dynamic>> get relationships => _relationships;
  List<Patient> get patients => _patients;
  Map<String, dynamic> get stats => _stats;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Modern state getters
  bool get isAuthenticated => _isAuthenticated;
  String get searchQuery => _searchQuery;
  String get selectedRegionFilter => _selectedRegionFilter;
  bool get focusActiveOutbreaks => _focusActiveOutbreaks;

  // List of all unique regions in the database
  List<String> get regionNames {
    final regions = _nodes
        .where((node) => node.labels.contains('Region'))
        .map((node) => node.properties['name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
    return ['All', ...regions];
  }

  // List of all unique locations in the database
  List<String> get locationNames => _nodes
      .where((node) => node.labels.contains('Location'))
      .map((node) => node.properties['name']?.toString() ?? '')
      .where((name) => name.isNotEmpty)
      .toList();

  // Custom filter logic
  List<GraphNode> get filteredNodes {
    List<GraphNode> baseNodes = _nodes;

    if (_focusActiveOutbreaks) {
      final allowedIds = <String>{};
      
      // 1. Find all Location nodes where patients are located (Patient Zero zones)
      final activeLocNames = _patients.map((p) => p.location).toSet();
      final activeLocNodes = _nodes.where((n) => 
        n.labels.contains('Location') && 
        activeLocNames.contains(n.properties['name']?.toString() ?? '')
      ).toList();
      
      for (var loc in activeLocNodes) {
        allowedIds.add(loc.id);
      }
      
      // 2. Find 1st-hop connections (CONNECTED_TO in relationships)
      final firstHopIds = <String>{};
      for (var locId in allowedIds) {
        for (var rel in _relationships) {
          if (rel['type'] == 'CONNECTED_TO') {
            if (rel['startId'] == locId) {
              firstHopIds.add(rel['endId']);
            } else if (rel['endId'] == locId) {
              firstHopIds.add(rel['startId']);
            }
          }
        }
      }
      allowedIds.addAll(firstHopIds);
      
      // 3. Find 2nd-hop connections from 1st-hop nodes
      final secondHopIds = <String>{};
      for (var locId in firstHopIds) {
        for (var rel in _relationships) {
          if (rel['type'] == 'CONNECTED_TO') {
            if (rel['startId'] == locId) {
              secondHopIds.add(rel['endId']);
            } else if (rel['endId'] == locId) {
              secondHopIds.add(rel['startId']);
            }
          }
        }
      }
      allowedIds.addAll(secondHopIds);
      
      // 4. Find all Region nodes that these allowed Location nodes belong to
      final allowedRegions = <String>{};
      for (var locId in allowedIds) {
        for (var rel in _relationships) {
          if (rel['type'] == 'BELONGS_TO' && rel['startId'] == locId) {
            allowedRegions.add(rel['endId']);
          }
        }
      }
      allowedIds.addAll(allowedRegions);
      
      baseNodes = _nodes.where((node) => allowedIds.contains(node.id)).toList();
    }

    return baseNodes.where((node) {
      final name = node.properties['name']?.toString().toLowerCase() ?? '';
      final category = node.properties['category']?.toString().toLowerCase() ?? '';
      final matchesSearch = name.contains(_searchQuery.toLowerCase()) || 
                            category.contains(_searchQuery.toLowerCase());
      
      if (_selectedRegionFilter == 'All') {
        return matchesSearch;
      }
      
      // If filtering by Region, we check if this node belongs to that region
      if (node.labels.contains('Region')) {
        return node.properties['name']?.toString() == _selectedRegionFilter && matchesSearch;
      }
      
      // For Location nodes, we look up if there is a BELONGS_TO relationship to the target Region node
      final targetRegionNode = _nodes.cast<GraphNode>().firstWhere(
        (n) => n.labels.contains('Region') && n.properties['name'] == _selectedRegionFilter,
        orElse: () => const GraphNode(id: '', labels: [], properties: {}),
      );
      
      if (targetRegionNode.id.isEmpty) return matchesSearch;

      final hasRegionRel = _relationships.any((rel) => 
        rel['startId'] == node.id && 
        rel['endId'] == targetRegionNode.id && 
        rel['type'] == 'BELONGS_TO'
      );
      
      return hasRegionRel && matchesSearch;
    }).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedRegionFilter(String region) {
    _selectedRegionFilter = region;
    notifyListeners();
  }

  void setFocusActiveOutbreaks(bool focus) {
    _focusActiveOutbreaks = focus;
    notifyListeners();
  }

  // --- MOCK AUTHENTICATION SYSTEM ---
  Future<bool> login(String username, String password) async {
    _isLoading = true;
    notifyListeners();
    
    // Simulate high-security delay
    await Future.delayed(const Duration(milliseconds: 600));
    
    if (username == 'epidemic_admin' && password == 'secure_gateway_2026') {
      _isAuthenticated = true;
      _errorMessage = null;
      _isLoading = false;
      notifyListeners();
      return true;
    } else {
      _errorMessage = 'Invalid gateway credentials';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void logout() {
    _isAuthenticated = false;
    notifyListeners();
  }

  // --- CORE GETTERS ---

  Future<void> fetchGraph() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final result = await getNodesUseCase.execute();
    final statsResult = await getDatabaseStatsUseCase.execute();
    final relsResult = await repository.getRelationships();

    result.fold(
      (failure) => _errorMessage = failure.message,
      (nodes) => _nodes = nodes,
    );

    statsResult.fold(
      (failure) => null,
      (stats) {
        _stats = {
          'database': stats['database'],
          'nodes': _formatCount(stats['nodes']),
          'relationships': _formatCount(stats['relationships']),
          'labels': stats['labels'],
        };
      },
    );

    relsResult.fold(
      (failure) => null,
      (rels) {
        _relationships = rels;
      },
    );

    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchPatients() async {
    _isLoading = true;
    notifyListeners();
    
    final result = await repository.getPatients();
    result.fold(
      (failure) => _errorMessage = failure.message,
      (patients) => _patients = patients,
    );
    
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addPatient(String name, String location) async {
    final result = await repository.addPatient(name, location);
    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) async {
        await fetchPatients();
        await fetchGraph(); // Sync graph to show DETECTED_AT relationship
      },
    );
  }

  Future<void> updatePatient({
    required String id, 
    required String name, 
    required String location,
  }) async {
    _isLoading = true;
    notifyListeners();

    final result = await repository.updatePatient(
      id: id,
      name: name,
      location: location,
    );

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );

    await fetchPatients();
    await fetchGraph();
  }

  Future<void> deletePatient(String id) async {
    final result = await repository.deletePatient(id);
    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) async {
        await fetchPatients();
        await fetchGraph(); // Sync graph
      },
    );
  }

  // --- LOCATION & CONNECTION CRUD ---

  Future<void> addLocation({
    required String name, 
    required int population, 
    required int households, 
    required String category, 
    required String regionName,
  }) async {
    _isLoading = true;
    notifyListeners();
    
    final result = await repository.addLocation(
      name: name,
      population: population,
      households: households,
      category: category,
      regionName: regionName,
    );

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );
    
    await fetchGraph();
  }

  Future<void> updateLocation({
    required String id, 
    required String name, 
    required int population, 
    required int households,
  }) async {
    _isLoading = true;
    notifyListeners();

    final result = await repository.updateLocation(
      id: id,
      name: name,
      population: population,
      households: households,
    );

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );

    await fetchGraph();
  }

  Future<void> deleteNode(String id) async {
    _isLoading = true;
    notifyListeners();

    final result = await repository.deleteNode(id);

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );

    await fetchGraph();
  }

  Future<void> addConnection(String fromName, String toName) async {
    _isLoading = true;
    notifyListeners();

    final result = await repository.addConnection(fromName, toName);

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );

    await fetchGraph();
  }

  Future<void> deleteConnection(String fromName, String toName) async {
    _isLoading = true;
    notifyListeners();

    final result = await repository.deleteConnection(fromName, toName);

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );

    await fetchGraph();
  }

  // --- SEED & RESET UTILITIES ---

  Future<void> seedTransitNetwork() async {
    _isLoading = true;
    notifyListeners();

    final result = await repository.seedTransitNetwork();

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );

    await fetchGraph();
    await fetchPatients(); // Trigger calculations updates
  }

  Future<void> resetDatabase() async {
    _isLoading = true;
    notifyListeners();

    final result = await repository.resetDatabase();

    result.fold(
      (failure) => _errorMessage = failure.message,
      (_) => null,
    );

    await fetchGraph();
    await fetchPatients();
  }

  String _formatCount(dynamic count) {
    int val = count is int ? count : int.tryParse(count.toString()) ?? 0;
    if (val >= 1000) return '${(val / 1000).toStringAsFixed(1)}K';
    return val.toString();
  }
}
