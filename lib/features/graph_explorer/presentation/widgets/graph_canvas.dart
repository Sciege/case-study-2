import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/entities/graph_node.dart';
import '../../domain/entities/patient.dart';
import '../providers/graph_provider.dart';

class GraphCanvas extends StatefulWidget {
  final List<GraphNode> nodes;
  final List<Map<String, dynamic>> relationships;
  final List<Patient> patients;
  final Function(dynamic nodeOrPatient, String label)? onNodeSelected;

  const GraphCanvas({
    super.key,
    required this.nodes,
    required this.relationships,
    required this.patients,
    this.onNodeSelected,
  });

  @override
  State<GraphCanvas> createState() => _GraphCanvasState();
}

class _GraphCanvasState extends State<GraphCanvas> with SingleTickerProviderStateMixin {
  final Map<String, Offset> _positions = {};
  final Map<String, Offset> _velocities = {};
  String? _draggedId;
  final Set<String> _pinnedIds = {};
  dynamic _selectedItem;
  String? _selectedType;

  late AnimationController _physicsController;
  final Random _random = Random(42);

  @override
  void initState() {
    super.initState();
    _initializePhysics();
  }

  void _initializePhysics() {
    _physicsController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_applyPhysicsTick);
    _physicsController.repeat();
  }

  @override
  void dispose() {
    _physicsController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant GraphCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateLayout();
  }

  void _updateLayout() {
    bool positionsChanged = false;
    
    // 1. Position Regions in a wide central circle
    final regionNodes = widget.nodes.where((n) => n.labels.contains('Region')).toList();
    final center = const Offset(450, 450);
    final regionRadius = 240.0;

    for (int i = 0; i < regionNodes.length; i++) {
      final region = regionNodes[i];
      if (!_positions.containsKey(region.id)) {
        final angle = (i * 2 * pi) / max(1, regionNodes.length);
        _positions[region.id] = center + Offset(cos(angle) * regionRadius, sin(angle) * regionRadius);
        _velocities[region.id] = Offset.zero;
        positionsChanged = true;
      }
    }

    // 2. Position Locations orbiting around their respective Region
    final locationNodes = widget.nodes.where((n) => n.labels.contains('Location')).toList();
    for (var loc in locationNodes) {
      if (!_positions.containsKey(loc.id)) {
        // Find which region it belongs to
        final belongsToRel = widget.relationships.firstWhere(
          (r) => r['startId'] == loc.id && r['type'] == 'BELONGS_TO',
          orElse: () => <String, dynamic>{},
        );
        
        Offset baseCenter = center;
        if (belongsToRel.isNotEmpty) {
          final regionId = belongsToRel['endId'];
          if (_positions.containsKey(regionId)) {
            baseCenter = _positions[regionId]!;
          }
        }
        
        // Give it a random offset around parent Region
        final angle = _random.nextDouble() * 2 * pi;
        final dist = 80.0 + _random.nextDouble() * 60.0;
        _positions[loc.id] = baseCenter + Offset(cos(angle) * dist, sin(angle) * dist);
        _velocities[loc.id] = Offset.zero;
        positionsChanged = true;
      }
    }

    // 3. Position Patient nodes orbiting around their detected Locations
    for (var patient in widget.patients) {
      if (!_positions.containsKey(patient.id)) {
        // Find location node matching patient.location
        final locNode = widget.nodes.cast<GraphNode>().firstWhere(
          (n) => n.labels.contains('Location') && n.properties['name'] == patient.location,
          orElse: () => const GraphNode(id: '', labels: [], properties: {}),
        );

        Offset baseCenter = center;
        if (locNode.id.isNotEmpty && _positions.containsKey(locNode.id)) {
          baseCenter = _positions[locNode.id]!;
        }

        final angle = _random.nextDouble() * 2 * pi;
        final dist = 40.0 + _random.nextDouble() * 20.0;
        _positions[patient.id] = baseCenter + Offset(cos(angle) * dist, sin(angle) * dist);
        _velocities[patient.id] = Offset.zero;
        positionsChanged = true;
      }
    }

    if (positionsChanged) {
      setState(() {});
    }
  }

  void _applyPhysicsTick() {
    if (widget.nodes.isEmpty) return;

    // Apply basic spring/attraction force-directed layout rules
    final kSpring = 0.04;
    final kRepulsion = 2500.0; // Increased to strongly push nodes apart
    final centerForce = 0.003; // Slightly reduced to prevent over-tightening
    final centerPoint = const Offset(450, 450);

    // Temp variables to hold forces
    Map<String, Offset> forces = {};
    for (var key in _positions.keys) {
      forces[key] = Offset.zero;
    }

    // 1. Center gravity force
    for (var id in _positions.keys) {
      if (id == _draggedId) continue;
      final pos = _positions[id]!;
      forces[id] = forces[id]! + (centerPoint - pos) * centerForce;
    }

    // 2. Repulsion between all nodes to avoid overlap
    final keys = _positions.keys.toList();
    for (int i = 0; i < keys.length; i++) {
      for (int j = i + 1; j < keys.length; j++) {
        final idA = keys[i];
        final idB = keys[j];
        if (idA == _draggedId || idB == _draggedId) continue;

        final posA = _positions[idA]!;
        final posB = _positions[idB]!;
        
        final diff = posB - posA;
        final dist = diff.distance;
        if (dist < 0.1) continue;

        // Push away
        if (dist < 260.0) { // Increased distance threshold for repulsion
          final forceMag = kRepulsion / (dist * dist);
          final dir = diff / dist;
          forces[idA] = forces[idA]! - dir * forceMag;
          forces[idB] = forces[idB]! + dir * forceMag;
        }
      }
    }

    // 3. Spring force for relationships (attract connected nodes)
    for (var rel in widget.relationships) {
      final startId = rel['startId'] as String;
      final endId = rel['endId'] as String;
      if (!_positions.containsKey(startId) || !_positions.containsKey(endId)) continue;

      final posA = _positions[startId]!;
      final posB = _positions[endId]!;
      final diff = posB - posA;
      final dist = diff.distance;
      if (dist < 0.1) continue;

      final targetDist = rel['type'] == 'BELONGS_TO' ? 180.0 : 130.0; // Increased spacing for cleaner structure
      final springForce = (dist - targetDist) * kSpring;
      final dir = diff / dist;

      if (startId != _draggedId) {
        forces[startId] = forces[startId]! + dir * springForce;
      }
      if (endId != _draggedId) {
        forces[endId] = forces[endId]! - dir * springForce;
      }
    }

    // 4. Spring force for patients to their detected locations
    for (var patient in widget.patients) {
      final locNode = widget.nodes.cast<GraphNode>().firstWhere(
        (n) => n.labels.contains('Location') && n.properties['name'] == patient.location,
        orElse: () => const GraphNode(id: '', labels: [], properties: {}),
      );
      if (locNode.id.isEmpty) continue;
      
      final startId = patient.id;
      final endId = locNode.id;
      if (!_positions.containsKey(startId) || !_positions.containsKey(endId)) continue;

      final posA = _positions[startId]!;
      final posB = _positions[endId]!;
      final diff = posB - posA;
      final dist = diff.distance;
      if (dist < 0.1) continue;

      final springForce = (dist - 55.0) * kSpring * 1.5; // Increased slightly for spacing
      final dir = diff / dist;

      if (startId != _draggedId) {
        forces[startId] = forces[startId]! + dir * springForce;
      }
      if (endId != _draggedId) {
        forces[endId] = forces[endId]! - dir * springForce;
      }
    }

    // Update positions and velocities
    setState(() {
      for (var id in _positions.keys) {
        if (id == _draggedId || _pinnedIds.contains(id)) continue;
        
        final force = forces[id]!;
        final vel = (_velocities[id]! + force) * 0.85; // Damping
        _velocities[id] = vel;
        
        // Clamp layout space limits
        var newPos = _positions[id]! + vel;
        newPos = Offset(
          newPos.dx.clamp(50.0, 850.0),
          newPos.dy.clamp(50.0, 850.0),
        );
        _positions[id] = newPos;
      }
    });
  }

  void _handleTapDown(TapDownDetails details) {
    final localPos = details.localPosition;
    
    // Check if clicked a Patient node (highest overlay priority)
    for (var patient in widget.patients) {
      final pos = _positions[patient.id];
      if (pos != null && (pos - localPos).distance < 20.0) {
        setState(() {
          _draggedId = patient.id;
          _selectedItem = patient;
          _selectedType = 'Patient';
        });
        if (widget.onNodeSelected != null) {
          widget.onNodeSelected!(patient, 'Patient');
        }
        return;
      }
    }

    // Check if clicked a Graph node
    for (var node in widget.nodes) {
      final pos = _positions[node.id];
      if (pos != null) {
        final radius = node.labels.contains('Region') ? 28.0 : 20.0;
        if ((pos - localPos).distance < radius) {
          final label = node.labels.contains('Region') ? 'Region' : 'Location';
          setState(() {
            _draggedId = node.id;
            _selectedItem = node;
            _selectedType = label;
          });
          if (widget.onNodeSelected != null) {
            widget.onNodeSelected!(node, label);
          }
          return;
        }
      }
    }

    // Clicked empty canvas space
    setState(() {
      _selectedItem = null;
      _selectedType = null;
    });
    if (widget.onNodeSelected != null) {
      widget.onNodeSelected!(null, '');
    }
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (_draggedId != null) {
      setState(() {
        _positions[_draggedId!] = details.localPosition;
        _pinnedIds.add(_draggedId!); // Mark as pinned during drag
      });
    }
  }

  void _handlePanEnd(DragEndDetails details) {
    _draggedId = null;
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    final localPos = details.localPosition;
    
    // Check if double clicked a Patient node
    for (var patient in widget.patients) {
      final pos = _positions[patient.id];
      if (pos != null && (pos - localPos).distance < 20.0) {
        setState(() {
          if (_pinnedIds.contains(patient.id)) {
            _pinnedIds.remove(patient.id);
          } else {
            _pinnedIds.add(patient.id);
          }
        });
        return;
      }
    }
    
    // Check if double clicked a Graph node (Region or Location)
    for (var node in widget.nodes) {
      final pos = _positions[node.id];
      if (pos != null) {
        final radius = node.labels.contains('Region') ? 28.0 : 20.0;
        if ((pos - localPos).distance < radius) {
          setState(() {
            if (_pinnedIds.contains(node.id)) {
              _pinnedIds.remove(node.id);
            } else {
              _pinnedIds.add(node.id);
            }
          });
          return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_positions.isEmpty) {
      _updateLayout();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                // Render Interactive Graph Canvas in an InteractiveViewer for zoom and pan support
                InteractiveViewer(
                  maxScale: 2.5,
                  minScale: 0.5,
                  boundaryMargin: const EdgeInsets.all(200),
                  child: GestureDetector(
                    onTapDown: _handleTapDown,
                    onDoubleTapDown: _handleDoubleTapDown,
                    onPanUpdate: _handlePanUpdate,
                    onPanEnd: _handlePanEnd,
                    child: CustomPaint(
                      size: const Size(900, 900),
                      painter: _GraphPainter(
                        nodes: widget.nodes,
                        relationships: widget.relationships,
                        patients: widget.patients,
                        positions: _positions,
                        pinnedIds: _pinnedIds,
                        selectedId: _selectedItem != null
                            ? (_selectedItem is Patient ? _selectedItem.id : _selectedItem.id)
                            : null,
                      ),
                    ),
                  ),
                ),

                // Floating quick statistics panel in upper-left corner
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.8),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.blueAccent, size: 14),
                        const SizedBox(width: 6),
                        const Text(
                          'Drag nodes to stretch graph • Pinch to zoom',
                          style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),

                // Selected Details Floating Info Panel in lower-right
                if (_selectedItem != null)
                  Positioned(
                    bottom: 16,
                    right: 16,
                    left: 16,
                    child: _buildDetailsCard(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEditLocationDialog(BuildContext context, GraphNode node) {
    final nameController = TextEditingController(text: node.properties['name']?.toString() ?? '');
    
    // Parse population and households safely
    final popVal = node.properties['population'];
    final houseVal = node.properties['households'];
    
    final popController = TextEditingController(
      text: popVal is int ? popVal.toString() : (int.tryParse(popVal?.toString() ?? '') ?? 0).toString()
    );
    final houseController = TextEditingController(
      text: houseVal is int ? houseVal.toString() : (int.tryParse(houseVal?.toString() ?? '') ?? 0).toString()
    );

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF0F0F0F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.tealAccent.withOpacity(0.2)),
        ),
        title: const Text('EDIT TRANSMISSION ZONE', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: const InputDecoration(labelText: 'LOCATION NAME', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: popController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: const InputDecoration(labelText: 'POPULATION', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: houseController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: const InputDecoration(labelText: 'HOUSEHOLDS', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('DISCARD', style: TextStyle(color: Colors.white38))),
          ElevatedButton(
            onPressed: () {
              final newName = nameController.text;
              final newPop = int.tryParse(popController.text) ?? 0;
              final newHouse = int.tryParse(houseController.text) ?? 0;
              
              if (newName.isNotEmpty) {
                context.read<GraphProvider>().updateLocation(
                  id: node.id,
                  name: newName,
                  population: newPop,
                  households: newHouse,
                );
                Navigator.pop(dialogCtx);
                setState(() {
                  _selectedItem = null; // Deselect to refresh graph
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Updated Location details for $newName'), backgroundColor: Colors.tealAccent),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.tealAccent),
            child: const Text('SAVE CHANGES', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteLocation(BuildContext context, GraphNode node) {
    final cityName = node.properties['name']?.toString() ?? 'City';
    
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF0F0F0F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.redAccent.withOpacity(0.2)),
        ),
        title: const Text('CONFIRM CITY DELETION', style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        content: Text(
          'Are you sure you want to permanently delete "$cityName"? This will sever all connected transit routes and outbreak patient associations.',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('CANCEL', style: TextStyle(color: Colors.white38))),
          ElevatedButton(
            onPressed: () {
              context.read<GraphProvider>().deleteNode(node.id);
              Navigator.pop(dialogCtx);
              setState(() {
                _selectedItem = null;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleted transmission zone: $cityName'), backgroundColor: Colors.redAccent),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('DELETE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showEditPatientDialog(BuildContext context, Patient patient) {
    final nameController = TextEditingController(text: patient.name);
    
    final cities = widget.nodes
        .where((n) => n.labels.contains('Location'))
        .map((n) => n.properties['name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();

    String selectedLocation = cities.contains(patient.location)
        ? patient.location
        : (cities.isNotEmpty ? cities.first : '');

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (stCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0F0F0F),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.amberAccent.withOpacity(0.2)),
          ),
          title: const Text('EDIT PATIENT OUTBREAK CASE', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(labelText: 'PATIENT NAME', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
              ),
              const SizedBox(height: 16),
              if (cities.isNotEmpty) ...[
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('DETECTED LOCATION', style: TextStyle(color: Colors.white38, fontSize: 10)),
                ),
                const SizedBox(height: 6),
                Theme(
                  data: Theme.of(context).copyWith(canvasColor: const Color(0xFF111111)),
                  child: DropdownButtonFormField<String>(
                    value: selectedLocation,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.02),
                      enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white10)),
                    ),
                    items: cities.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          selectedLocation = val;
                        });
                      }
                    },
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('DISCARD', style: TextStyle(color: Colors.white38))),
            ElevatedButton(
              onPressed: () {
                final newName = nameController.text;
                if (newName.isNotEmpty) {
                  context.read<GraphProvider>().updatePatient(
                    id: patient.id,
                    name: newName,
                    location: selectedLocation,
                  );
                  Navigator.pop(dialogCtx);
                  setState(() {
                    _selectedItem = null; // deselect to reload
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Updated patient details for $newName'), backgroundColor: Colors.amberAccent),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.amberAccent),
              child: const Text('SAVE CHANGES', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeletePatient(BuildContext context, Patient patient) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF0F0F0F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.redAccent.withOpacity(0.2)),
        ),
        title: const Text('CONFIRM CASE DELETION', style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        content: Text(
          'Are you sure you want to permanently delete patient "${patient.name}"? This removes the active outbreak vector from our tracking model.',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('CANCEL', style: TextStyle(color: Colors.white38))),
          ElevatedButton(
            onPressed: () {
              context.read<GraphProvider>().deletePatient(patient.id);
              Navigator.pop(dialogCtx);
              setState(() {
                _selectedItem = null;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleted Patient Zero case: ${patient.name}'), backgroundColor: Colors.redAccent),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('DELETE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard() {
    final isPatient = _selectedItem is Patient;
    String title = '';
    String subtitle = '';
    Map<String, dynamic> props = {};
    
    String threatLevel = 'NONE';
    String hotspotSource = '';

    if (isPatient) {
      title = _selectedItem.name;
      subtitle = 'Patient Outbreak Case';
      props = {
        'Infection Source': 'Patient Zero',
        'Detected Location': _selectedItem.location,
        'Simulation Risk Impact': '${_selectedItem.impact} people in area',
      };
    } else {
      title = _selectedItem.properties['name'] ?? 'Unknown Node';
      subtitle = _selectedType == 'Region' ? 'Regional Hub Administrative Node' : 'Secondary Outbreak Transmission Zone';
      props = Map<String, dynamic>.from(_selectedItem.properties);

      if (_selectedType == 'Location') {
        final name = title.toLowerCase();
        final isInfected = widget.patients.any((p) => p.location.toLowerCase() == name);
        if (isInfected) {
          threatLevel = 'HOTSPOT';
        } else {
          // Check 1st hop neighbors
          final hotspotCities = widget.patients.map((p) => p.location.toLowerCase()).toSet();
          final neighbors = widget.relationships.where((rel) {
            if (rel['type'] != 'CONNECTED_TO') return false;
            final from = (rel['from'] ?? '').toString().toLowerCase();
            final to = (rel['to'] ?? '').toString().toLowerCase();
            return (from == name && hotspotCities.contains(to)) ||
                   (to == name && hotspotCities.contains(from));
          }).toList();

          // Check same-region containment risk
          final infectedRegions = <String>{};
          for (var patient in widget.patients) {
            final locNode = widget.nodes.cast<GraphNode>().firstWhere(
              (n) => n.labels.contains('Location') && n.properties['name']?.toString().toLowerCase() == patient.location.toLowerCase(),
              orElse: () => const GraphNode(id: '', labels: [], properties: {}),
            );
            if (locNode.id.isNotEmpty) {
              for (var rel in widget.relationships) {
                if (rel['type'] == 'BELONGS_TO' && rel['startId'] == locNode.id) {
                  infectedRegions.add(rel['endId'] as String);
                }
              }
            }
          }

          bool isSameRegionNeighbor = false;
          String thisLocationId = '';
          final matchedLoc = widget.nodes.cast<GraphNode>().firstWhere((n) => n.labels.contains('Location') && n.properties['name']?.toString().toLowerCase() == name, orElse: () => const GraphNode(id: '', labels: [], properties: {}));
          if (matchedLoc.id.isNotEmpty) {
            thisLocationId = matchedLoc.id;
            for (var rel in widget.relationships) {
              if (rel['type'] == 'BELONGS_TO' && rel['startId'] == thisLocationId) {
                if (infectedRegions.contains(rel['endId'] as String)) {
                  isSameRegionNeighbor = true;
                  final regNode = widget.nodes.cast<GraphNode>().firstWhere((n) => n.id == rel['endId'], orElse: () => const GraphNode(id: '', labels: [], properties: {}));
                  hotspotSource = regNode.properties['name']?.toString() ?? 'Regional Hub';
                  break;
                }
              }
            }
          }

          if (neighbors.isNotEmpty || isSameRegionNeighbor) {
            threatLevel = 'HIGH';
            if (neighbors.isNotEmpty) {
              final relatedRel = neighbors.first;
              final from = relatedRel['from'] ?? '';
              final to = relatedRel['to'] ?? '';
              final hotspotCity = hotspotCities.contains(from.toString().toLowerCase()) ? from.toString() : to.toString();
              hotspotSource = 'transit connection to $hotspotCity';
            } else {
              String infectedCityName = '';
              for (var patient in widget.patients) {
                final pLoc = widget.nodes.cast<GraphNode>().firstWhere((n) => n.labels.contains('Location') && n.properties['name']?.toString().toLowerCase() == patient.location.toLowerCase(), orElse: () => const GraphNode(id: '', labels: [], properties: {}));
                if (pLoc.id.isNotEmpty) {
                  final belongsToSameRegion = widget.relationships.any((r) => r['type'] == 'BELONGS_TO' && r['startId'] == pLoc.id && infectedRegions.contains(r['endId']));
                  if (belongsToSameRegion) {
                    infectedCityName = pLoc.properties['name']?.toString() ?? 'Hotspot';
                    break;
                  }
                }
              }
              hotspotSource = 'same region containment as $infectedCityName';
            }
          } else {
            // Check 2nd hop neighbors
            final firstHopNeighbors = <String>{};
            for (var rel in widget.relationships) {
              if (rel['type'] != 'CONNECTED_TO') continue;
              final from = (rel['from'] ?? '').toString().toLowerCase();
              final to = (rel['to'] ?? '').toString().toLowerCase();
              if (hotspotCities.contains(from)) firstHopNeighbors.add(to);
              if (hotspotCities.contains(to)) firstHopNeighbors.add(from);
            }
            firstHopNeighbors.removeAll(hotspotCities);

            final secondHopNeighbors = widget.relationships.where((rel) {
              if (rel['type'] != 'CONNECTED_TO') return false;
              final from = (rel['from'] ?? '').toString().toLowerCase();
              final to = (rel['to'] ?? '').toString().toLowerCase();
              return (from == name && firstHopNeighbors.contains(to)) ||
                     (to == name && firstHopNeighbors.contains(from));
            }).toList();

            if (secondHopNeighbors.isNotEmpty) {
              threatLevel = 'MODERATE';
            }
          }
        }
      }
    }

    Color alertColor = Colors.blueAccent;
    if (isPatient || threatLevel == 'HOTSPOT') {
      alertColor = Colors.redAccent;
    } else if (threatLevel == 'HIGH') {
      alertColor = Colors.orangeAccent;
    } else if (threatLevel == 'MODERATE') {
      alertColor = Colors.amberAccent;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF111111).withOpacity(0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: alertColor.withOpacity(0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: alertColor.withOpacity(0.15),
            blurRadius: 15,
            spreadRadius: 2,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                isPatient ? Icons.biotech : (_selectedType == 'Region' ? Icons.dns : Icons.location_on),
                color: alertColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10)),
                  ],
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                onPressed: () => setState(() => _selectedItem = null),
              ),
            ],
          ),
          const Divider(height: 20, color: Colors.white10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: props.entries.where((e) => e.key != 'name').map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${e.key}: ', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                    Text('${e.value}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
              );
            }).toList(),
          ),
          if (!isPatient && _selectedType == 'Location' && threatLevel != 'NONE') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: alertColor.withOpacity(0.06),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: alertColor.withOpacity(0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    threatLevel == 'HOTSPOT' ? Icons.gpp_bad : Icons.warning_amber_rounded,
                    color: alertColor,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      threatLevel == 'HOTSPOT'
                          ? 'ACTIVE OUTBREAK HOTSPOT • DETECTED PATIENT ZERO CASE'
                          : (threatLevel == 'HIGH'
                              ? 'HIGH TRANSMISSION THREAT • Proximity: $hotspotSource (${(props['population'] ?? 0)} people at risk)'
                              : 'MODERATE VECTOR WARNING • Secondary transit threat (2-hop proximity to hotspot)'),
                      style: TextStyle(
                        color: alertColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (isPatient) ...[
            const Divider(height: 20, color: Colors.white10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showEditPatientDialog(context, _selectedItem as Patient),
                  icon: const Icon(Icons.edit, size: 14, color: Colors.black),
                  label: const Text('EDIT CASE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amberAccent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () => _confirmDeletePatient(context, _selectedItem as Patient),
                  icon: const Icon(Icons.delete, size: 14, color: Colors.redAccent),
                  label: const Text('DELETE CASE', style: TextStyle(fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.redAccent.withOpacity(0.5)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ],
            )
          ],
          if (!isPatient && _selectedType == 'Location') ...[
            const Divider(height: 20, color: Colors.white10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showEditLocationDialog(context, _selectedItem as GraphNode),
                  icon: const Icon(Icons.edit, size: 14, color: Colors.black),
                  label: const Text('EDIT CITY DETAILS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.tealAccent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () => _confirmDeleteLocation(context, _selectedItem as GraphNode),
                  icon: const Icon(Icons.delete, size: 14, color: Colors.redAccent),
                  label: const Text('DELETE CITY', style: TextStyle(fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.redAccent.withOpacity(0.5)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ],
            )
          ]
        ],
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  final List<GraphNode> nodes;
  final List<Map<String, dynamic>> relationships;
  final List<Patient> patients;
  final Map<String, Offset> positions;
  final Set<String> pinnedIds;
  final String? selectedId;

  _GraphPainter({
    required this.nodes,
    required this.relationships,
    required this.patients,
    required this.positions,
    required this.pinnedIds,
    this.selectedId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (positions.isEmpty) return;

    // --- PAINTS DEFINITIONS ---
    final paintBelongsTo = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final paintConnectedTo = Paint()
      ..color = Colors.tealAccent.withOpacity(0.4)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final paintPatientLink = Paint()
      ..color = Colors.redAccent.withOpacity(0.3)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    // 1. Draw BELONGS_TO and CONNECTED_TO relationships
    for (var rel in relationships) {
      final startId = rel['startId'] as String;
      final endId = rel['endId'] as String;
      if (!positions.containsKey(startId) || !positions.containsKey(endId)) continue;

      final startPos = positions[startId]!;
      final endPos = positions[endId]!;
      
      if (rel['type'] == 'BELONGS_TO') {
        canvas.drawLine(startPos, endPos, paintBelongsTo);
      } else if (rel['type'] == 'CONNECTED_TO') {
        // Draw dashed transit connection links
        _drawDashedLine(canvas, startPos, endPos, paintConnectedTo, dashWidth: 5.0, dashSpace: 5.0);
        // Draw transmission direction arrows
        _drawDirectionalArrow(canvas, startPos, endPos, Colors.tealAccent.withOpacity(0.6));
      }
    }

    // 2. Draw Patient-to-Location ties (DETECTED_AT mockup)
    for (var patient in patients) {
      final locNode = nodes.cast<GraphNode>().firstWhere(
        (n) => n.labels.contains('Location') && n.properties['name'] == patient.location,
        orElse: () => const GraphNode(id: '', labels: [], properties: {}),
      );
      if (locNode.id.isEmpty) continue;
      
      final startPos = positions[patient.id];
      final endPos = positions[locNode.id];
      if (startPos != null && endPos != null) {
        _drawDashedLine(canvas, startPos, endPos, paintPatientLink, dashWidth: 3.0, dashSpace: 3.0);
      }
    }

    // 3. Draw OUTBREAK IMPACT RADIATIONS for Locations with Patient Zeros
    for (var patient in patients) {
      final locNode = nodes.cast<GraphNode>().firstWhere(
        (n) => n.labels.contains('Location') && n.properties['name'] == patient.location,
        orElse: () => const GraphNode(id: '', labels: [], properties: {}),
      );
      if (locNode.id.isEmpty) continue;
      final locPos = positions[locNode.id];
      if (locPos != null) {
        final ripplePaint = Paint()
          ..color = Colors.redAccent.withOpacity(0.08)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(locPos, 65.0, ripplePaint); // Primary risk impact ring

        final outerRipple = Paint()
          ..color = Colors.redAccent.withOpacity(0.03)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(locPos, 120.0, outerRipple); // Secondary risk impact ring
      }
    }

    // 4. Draw Nodes (Regions first, then Locations, then Patients)
    // --- Regions ---
    for (var node in nodes.where((n) => n.labels.contains('Region'))) {
      final pos = positions[node.id];
      if (pos == null) continue;
      
      final isSelected = node.id == selectedId;
      _drawNodeCircle(canvas, pos, 28.0, 
        fillColor: const Color(0xFF0F1E36),
        borderColor: isSelected ? Colors.cyanAccent : const Color(0xFF1E88E5),
        borderWidth: isSelected ? 4.0 : 2.5,
        shadowColor: const Color(0xFF1E88E5).withOpacity(isSelected ? 0.6 : 0.2),
      );

      // Draw pushpin for pinned region
      if (pinnedIds.contains(node.id)) {
        final pinPaint = Paint()
          ..color = Colors.cyanAccent
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pos + const Offset(20, -20), 4.0, pinPaint);
        canvas.drawCircle(pos + const Offset(20, -20), 2.0, Paint()..color = Colors.white);
      }

      // Node label text
      _drawNodeText(canvas, pos, node.properties['name']?.toString() ?? 'Region', isRegion: true);
    }

    // --- Locations ---
    for (var node in nodes.where((n) => n.labels.contains('Location'))) {
      final pos = positions[node.id];
      if (pos == null) continue;

      final name = node.properties['name']?.toString() ?? '';
      final isInfected = patients.any((p) => p.location.toLowerCase() == name.toLowerCase());
      final isSelected = node.id == selectedId;

      // Check 1st hop neighbors
      final hotspotCities = patients.map((p) => p.location.toLowerCase()).toSet();
      final is1stHopNeighbor = relationships.any((rel) {
        if (rel['type'] != 'CONNECTED_TO') return false;
        final from = (rel['from'] ?? '').toString().toLowerCase();
        final to = (rel['to'] ?? '').toString().toLowerCase();
        return (from == name.toLowerCase() && hotspotCities.contains(to)) ||
               (to == name.toLowerCase() && hotspotCities.contains(from));
      });

      // Find what regions are active outbreak hotspots
      final infectedRegions = <String>{};
      for (var patient in patients) {
        final locNode = nodes.cast<GraphNode>().firstWhere(
          (n) => n.labels.contains('Location') && n.properties['name']?.toString().toLowerCase() == patient.location.toLowerCase(),
          orElse: () => const GraphNode(id: '', labels: [], properties: {}),
        );
        if (locNode.id.isNotEmpty) {
          for (var rel in relationships) {
            if (rel['type'] == 'BELONGS_TO' && rel['startId'] == locNode.id) {
              infectedRegions.add(rel['endId'] as String);
            }
          }
        }
      }

      // Check if this location belongs to any infected region
      bool isSameRegionNeighbor = false;
      for (var rel in relationships) {
        if (rel['type'] == 'BELONGS_TO' && rel['startId'] == node.id) {
          if (infectedRegions.contains(rel['endId'] as String)) {
            isSameRegionNeighbor = true;
            break;
          }
        }
      }

      final isHighThreat = is1stHopNeighbor || isSameRegionNeighbor;

      // Check 2nd hop neighbors
      final firstHopNeighbors = <String>{};
      for (var rel in relationships) {
        if (rel['type'] != 'CONNECTED_TO') continue;
        final from = (rel['from'] ?? '').toString().toLowerCase();
        final to = (rel['to'] ?? '').toString().toLowerCase();
        if (hotspotCities.contains(from)) firstHopNeighbors.add(to);
        if (hotspotCities.contains(to)) firstHopNeighbors.add(from);
      }
      firstHopNeighbors.removeAll(hotspotCities);

      final is2ndHopNeighbor = relationships.any((rel) {
        if (rel['type'] != 'CONNECTED_TO') return false;
        final from = (rel['from'] ?? '').toString().toLowerCase();
        final to = (rel['to'] ?? '').toString().toLowerCase();
        return (from == name.toLowerCase() && firstHopNeighbors.contains(to)) ||
               (to == name.toLowerCase() && firstHopNeighbors.contains(from));
      });

      Color nodeFillColor = const Color(0xFF0C2424);
      Color nodeBorderColor = Colors.tealAccent;
      Color shadowColor = Colors.teal;

      if (isInfected) {
        nodeFillColor = const Color(0xFF381014);
        nodeBorderColor = Colors.redAccent;
        shadowColor = Colors.red;
      } else if (isHighThreat) {
        nodeFillColor = const Color(0xFF3B1E0C);
        nodeBorderColor = Colors.orangeAccent;
        shadowColor = Colors.orange;
      } else if (is2ndHopNeighbor) {
        nodeFillColor = const Color(0xFF2C280D);
        nodeBorderColor = Colors.amberAccent;
        shadowColor = Colors.amber;
      }

      _drawNodeCircle(canvas, pos, 20.0,
        fillColor: nodeFillColor,
        borderColor: isSelected ? nodeBorderColor : nodeBorderColor.withOpacity(0.7),
        borderWidth: isSelected ? 3.5 : 2.0,
        shadowColor: shadowColor.withOpacity(isSelected ? 0.5 : 0.1),
      );

      // Draw pushpin for pinned location
      if (pinnedIds.contains(node.id)) {
        final pinPaint = Paint()
          ..color = Colors.tealAccent
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pos + const Offset(14, -14), 4.0, pinPaint);
        canvas.drawCircle(pos + const Offset(14, -14), 2.0, Paint()..color = Colors.white);
      }

      // Draw secondary pulsing outline ring for active risk alerts
      if (isHighThreat) {
        final alertPaint = Paint()
          ..color = Colors.orangeAccent.withOpacity(0.2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        canvas.drawCircle(pos, 28.0, alertPaint);
      } else if (is2ndHopNeighbor) {
        final alertPaint = Paint()
          ..color = Colors.amberAccent.withOpacity(0.12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;
        canvas.drawCircle(pos, 26.0, alertPaint);
      }

      _drawNodeText(canvas, pos, node.properties['name']?.toString() ?? 'Location', isRegion: false);
    }

    // --- Patients ---
    for (var patient in patients) {
      final pos = positions[patient.id];
      if (pos == null) continue;

      final isSelected = patient.id == selectedId;
      _drawNodeCircle(canvas, pos, 12.0,
        fillColor: const Color(0xFF6B1A24),
        borderColor: Colors.redAccent,
        borderWidth: isSelected ? 3.0 : 1.5,
        shadowColor: Colors.redAccent.withOpacity(0.6),
      );

      // Draw pushpin for pinned patient
      if (pinnedIds.contains(patient.id)) {
        final pinPaint = Paint()
          ..color = Colors.redAccent
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pos + const Offset(8, -8), 3.0, pinPaint);
        canvas.drawCircle(pos + const Offset(8, -8), 1.5, Paint()..color = Colors.white);
      }

      // Small symbol "P"
      const textStyle = TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold);
      final textPainter = TextPainter(
        text: const TextSpan(text: 'P', style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, pos - Offset(textPainter.width / 2, textPainter.height / 2));
    }
  }

  void _drawNodeCircle(Canvas canvas, Offset center, double radius, {
    required Color fillColor,
    required Color borderColor,
    required double borderWidth,
    required Color shadowColor,
  }) {
    // 1. Shadow glow
    final shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(center, radius + 2, shadowPaint);

    // 2. Fill circle
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, fillPaint);

    // 3. Border ring
    final borderPaint = Paint()
      ..color = borderColor
      ..strokeWidth = borderWidth
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius, borderPaint);
  }

  void _drawNodeText(Canvas canvas, Offset center, String text, {required bool isRegion}) {
    // Shorten long Manila names for presentation elegance
    final displayName = text.replaceAll('NATIONAL CAPITAL REGION', 'NCR').replaceAll('City of ', '');
    
    final textStyle = TextStyle(
      color: Colors.white.withOpacity(0.85),
      fontSize: isRegion ? 9.5 : 8.0,
      fontWeight: isRegion ? FontWeight.bold : FontWeight.normal,
      shadows: const [
        Shadow(blurRadius: 4.0, color: Colors.black, offset: Offset(1.0, 1.0))
      ],
    );

    final textPainter = TextPainter(
      text: TextSpan(text: displayName, style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();

    // Place label below the node circle
    final yOffset = isRegion ? 36.0 : 26.0;
    textPainter.paint(
      canvas, 
      center - Offset(textPainter.width / 2, -yOffset)
    );
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint, {
    required double dashWidth,
    required double dashSpace,
  }) {
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final len = sqrt(dx * dx + dy * dy);
    if (len < 0.1) return;

    final dirX = dx / len;
    final dirY = dy / len;
    
    double currentDist = 0.0;
    while (currentDist < len) {
      final start = p1 + Offset(dirX * currentDist, dirY * currentDist);
      currentDist += dashWidth;
      final end = p1 + Offset(dirX * min(currentDist, len), dirY * min(currentDist, len));
      canvas.drawLine(start, end, paint);
      currentDist += dashSpace;
    }
  }

  void _drawDirectionalArrow(Canvas canvas, Offset from, Offset to, Color color) {
    final dir = to - from;
    final dist = dir.distance;
    if (dist < 40.0) return; // Don't draw if too short/overlapping

    // Arrowhead positioned at 60% of connection line length
    final arrowPos = from + dir * 0.65; 
    final unitDir = dir / dist;

    // Normal orthogonal vector
    final normal = Offset(-unitDir.dy, unitDir.dx);

    final arrowSize = 6.0;
    final arrowBack = arrowPos - unitDir * arrowSize;
    final arrowLeft = arrowBack + normal * (arrowSize * 0.7);
    final arrowRight = arrowBack - normal * (arrowSize * 0.7);

    final path = Path()
      ..moveTo(arrowPos.dx, arrowPos.dy)
      ..lineTo(arrowLeft.dx, arrowLeft.dy)
      ..lineTo(arrowRight.dx, arrowRight.dy)
      ..close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GraphPainter oldDelegate) {
    return oldDelegate.selectedId != selectedId ||
           oldDelegate.nodes.length != nodes.length ||
           oldDelegate.relationships.length != relationships.length ||
           oldDelegate.patients.length != patients.length ||
           oldDelegate.positions != positions;
  }
}
