import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/entities/graph_node.dart';
import '../providers/graph_provider.dart';

class SecondPage extends StatefulWidget {
  const SecondPage({super.key});

  @override
  State<SecondPage> createState() => _SecondPageState();
}

class _SecondPageState extends State<SecondPage> {
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();

  String? _routeFromLocation;
  String? _routeToLocation;

  void _showAddTransitRouteDialog(GraphProvider provider, {String? lockedFromLocation}) {
    final locations = provider.locationNames;
    if (locations.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need at least 2 Location nodes to connect.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    _routeFromLocation = lockedFromLocation ?? locations.first;
    _routeToLocation = locations.firstWhere((loc) => loc != _routeFromLocation, orElse: () => locations.last);

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0A0A0A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.redAccent.withOpacity(0.2)),
          ),
          title: Row(
            children: [
              const Icon(Icons.alt_route, color: Colors.redAccent, size: 20),
              const SizedBox(width: 8),
              Text(
                lockedFromLocation != null ? 'ADD OUTBREAK TRANSIT' : 'ESTABLISH TRANSIT PATHWAY',
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.5),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                lockedFromLocation != null 
                    ? 'Establish a transit route directly from the patient zero zone to simulate infection spread.'
                    : 'Create a CONNECTED_TO bidirectional transit bridge. Disease outbreaks spread through these channels.',
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
              const SizedBox(height: 20),
              lockedFromLocation != null
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white.withOpacity(0.08)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_outline, color: Colors.orangeAccent, size: 14),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'LOCKED START ZONE: $_routeFromLocation',
                              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    )
                  : DropdownButtonFormField<String>(
                      value: _routeFromLocation,
                      dropdownColor: const Color(0xFF0F0F0F),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(labelText: 'STARTING NODE (A)', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
                      items: locations.map((loc) => DropdownMenuItem(value: loc, child: Text(loc))).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            _routeFromLocation = val;
                            if (_routeToLocation == _routeFromLocation) {
                              _routeToLocation = locations.firstWhere((loc) => loc != _routeFromLocation, orElse: () => locations.last);
                            }
                          });
                        }
                      },
                    ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _routeToLocation,
                dropdownColor: const Color(0xFF0F0F0F),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(labelText: 'DESTINATION NODE (B)', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
                items: locations.where((loc) => loc != _routeFromLocation).map((loc) => DropdownMenuItem(value: loc, child: Text(loc))).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => _routeToLocation = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('CANCEL', style: TextStyle(color: Colors.white38))),
            ElevatedButton(
              onPressed: () {
                if (_routeFromLocation != null && _routeToLocation != null && _routeFromLocation != _routeToLocation) {
                  provider.addConnection(_routeFromLocation!, _routeToLocation!);
                  Navigator.pop(dialogCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Transit Link Created: ${_routeFromLocation} <---> ${_routeToLocation}'),
                      backgroundColor: Colors.tealAccent,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Connections must be between two distinct nodes.'), backgroundColor: Colors.redAccent),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('ESTABLISH LINK', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GraphProvider>().fetchPatients();
    });
  }

  void _addPatient() {
    if (_nameController.text.isNotEmpty && _locationController.text.isNotEmpty) {
      context.read<GraphProvider>().addPatient(
        _nameController.text,
        _locationController.text,
      );
      _nameController.clear();
      _locationController.clear();
      Navigator.pop(context);
    }
  }

  void _showAddPatientDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F0F0F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.redAccent.withOpacity(0.2)),
        ),
        title: const Row(
          children: [
            Icon(Icons.biotech, color: Colors.redAccent, size: 20),
            SizedBox(width: 8),
            Text('INITIAL OUTBREAK SIMULATOR', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Designate a new outbreak "Patient Zero". The simulator will traverse transit connections to map risk exposure zones.',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'PATIENT ZERO DESIGNATION/NAME',
                labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1.0),
                filled: true,
                fillColor: Colors.black,
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white.withOpacity(0.08))),
                focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.redAccent)),
              ),
            ),
            const SizedBox(height: 16),
            
            // Autocomplete city location selection
            Autocomplete<String>(
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text == '') {
                  return const Iterable<String>.empty();
                }
                return context.read<GraphProvider>().locationNames.where((String option) {
                  return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
                });
              },
              onSelected: (String selection) {
                _locationController.text = selection;
              },
              fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                controller.addListener(() {
                  _locationController.text = controller.text;
                });
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'OUTBREAK START ZONE (e.g. City of Manila)',
                    labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1.0),
                    filled: true,
                    fillColor: Colors.black,
                    prefixIcon: const Icon(Icons.location_on, color: Colors.white38, size: 16),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white.withOpacity(0.08))),
                    focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.redAccent)),
                  ),
                );
              },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    color: const Color(0xFF0F0F0F),
                    elevation: 8.0,
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 280,
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: options.length,
                        itemBuilder: (BuildContext context, int index) {
                          final String option = options.elementAt(index);
                          return ListTile(
                            title: Text(option, style: const TextStyle(color: Colors.white, fontSize: 12)),
                            onTap: () => onSelected(option),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('DISMISS', style: TextStyle(color: Colors.white38))),
          ElevatedButton(
            onPressed: _addPatient, 
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('INITIATE SIMULATION', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('OUTBREAK TRAJECTORY CENTER', style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold, fontSize: 15)),
        backgroundColor: Colors.black,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () => _showAddTransitRouteDialog(context.read<GraphProvider>()),
            icon: const Icon(Icons.alt_route, color: Colors.tealAccent, size: 16),
            label: const Text('ADD ROUTE', style: TextStyle(color: Colors.tealAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Consumer<GraphProvider>(
        builder: (context, provider, child) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Mission brief banner
              Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.02),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent.withOpacity(0.15)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.shield_outlined, color: Colors.redAccent, size: 22),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('EPIDEMIOLOGICAL DUAL-HOP SIMULATION', style: TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                          SizedBox(height: 4),
                          Text(
                            'Active simulations leverage recursive graph relationships to trace vectors over transit routes, mapping secondary contact exposures.',
                            style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
                child: Text(
                  'ACTIVE EXPERIMENTATION SIMULATIONS',
                  style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                ),
              ),

              Expanded(
                child: provider.isLoading
                    ? const Center(child: CircularProgressIndicator(color: Colors.redAccent))
                    : provider.patients.isEmpty
                        ? const Center(child: Text('No active simulation experiments. Press Initiate in footer.', style: TextStyle(color: Colors.white24, fontSize: 12)))
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: provider.patients.length,
                            itemBuilder: (context, index) {
                              final patient = provider.patients[index];
                              return _buildDetailedPatientCard(patient, provider);
                            },
                          ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddPatientDialog,
        backgroundColor: Colors.redAccent,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('INITIATE NEW OUTBREAK', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
      ),
    );
  }

  Widget _buildDetailedPatientCard(dynamic patient, GraphProvider provider) {
    // Dynamically calculate infected cities trail (1st and 2nd hop contacts)
    // 1st hop: Location nodes having CONNECTED_TO link directly to start location
    final List<String> primaryTransitLinks = [];
    final List<Map<String, String>> secondaryTransitLinks = []; // Track { 'city': name, 'from': primName }

    // Find start location node ID
    final startLocNode = provider.nodes.cast<GraphNode>().firstWhere(
      (n) => n.labels.contains('Location') && n.properties['name'] == patient.location,
      orElse: () => GraphNode(id: '', labels: [], properties: {}),
    );

    if (startLocNode.id.isNotEmpty) {
      // Find direct connections (1st-hop)
      for (var rel in provider.relationships) {
        if (rel['type'] == 'CONNECTED_TO') {
          if (rel['startId'] == startLocNode.id) {
            final targetNode = provider.nodes.cast<GraphNode>().firstWhere((n) => n.id == rel['endId'], orElse: () => GraphNode(id: '', labels: [], properties: {}));
            final name = targetNode.properties['name']?.toString() ?? '';
            if (name.isNotEmpty && !primaryTransitLinks.contains(name)) {
              primaryTransitLinks.add(name);
            }
          } else if (rel['endId'] == startLocNode.id) {
            final targetNode = provider.nodes.cast<GraphNode>().firstWhere((n) => n.id == rel['startId'], orElse: () => GraphNode(id: '', labels: [], properties: {}));
            final name = targetNode.properties['name']?.toString() ?? '';
            if (name.isNotEmpty && !primaryTransitLinks.contains(name)) {
              primaryTransitLinks.add(name);
            }
          }
        }
      }

      // Find secondary connections (2nd-hop)
      for (var primName in primaryTransitLinks) {
        final primNode = provider.nodes.cast<GraphNode>().firstWhere((n) => n.properties['name'] == primName, orElse: () => GraphNode(id: '', labels: [], properties: {}));
        if (primNode.id.isEmpty) continue;
        
        for (var rel in provider.relationships) {
          if (rel['type'] == 'CONNECTED_TO') {
            String otherId = '';
            if (rel['startId'] == primNode.id) {
              otherId = rel['endId'];
            } else if (rel['endId'] == primNode.id) {
              otherId = rel['startId'];
            }
            
            if (otherId.isNotEmpty && otherId != startLocNode.id) {
              final secNode = provider.nodes.cast<GraphNode>().firstWhere((n) => n.id == otherId, orElse: () => GraphNode(id: '', labels: [], properties: {}));
              final name = secNode.properties['name']?.toString() ?? '';
              if (name.isNotEmpty && 
                  name != patient.location && 
                  !primaryTransitLinks.contains(name)) {
                final alreadyExists = secondaryTransitLinks.any((link) => link['city'] == name && link['from'] == primName);
                if (!alreadyExists) {
                  secondaryTransitLinks.add({
                    'city': name,
                    'from': primName,
                  });
                }
              }
            }
          }
        }
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.redAccent.withOpacity(0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person, color: Colors.redAccent, size: 18),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(patient.name.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                  const Text('OUTBREAK ZERO VECTORS SOURCE', style: TextStyle(color: Colors.white38, fontSize: 9)),
                ],
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.white24, size: 20),
                onPressed: () => provider.deletePatient(patient.id),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Outbreak analytics row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('PRIMARY INFECTION ZONE', style: TextStyle(color: Colors.white38, fontSize: 9)),
                    const SizedBox(height: 4),
                    Text(patient.location, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              Container(
                width: 1.5,
                height: 35,
                color: Colors.white10,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TOTAL POPULATION AT RISK', style: TextStyle(color: Colors.white38, fontSize: 9)),
                    const SizedBox(height: 4),
                    Text(
                      patient.impact >= 1000000 
                          ? '${(patient.impact / 1000000).toStringAsFixed(2)}M people'
                          : (patient.impact >= 1000 ? '${(patient.impact / 1000).toStringAsFixed(1)}K people' : '${patient.impact} people'),
                      style: const TextStyle(color: Colors.redAccent, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          
          const Divider(height: 32, color: Colors.white10),
          
          // Vector spread details (Wow factor custom path tracer list)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('EPIDEMIOLOGICAL TRAJECTORY MAPPING:', style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
              TextButton.icon(
                onPressed: () => _showAddTransitRouteDialog(provider, lockedFromLocation: patient.location),
                icon: const Icon(Icons.add_road, color: Colors.orangeAccent, size: 12),
                label: const Text('ADD TRANSIT CORRIDOR', style: TextStyle(color: Colors.orangeAccent, fontSize: 9, fontWeight: FontWeight.bold)),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // 1st Hop Direct Routes
          _buildFirstHopRow(
            items: primaryTransitLinks,
            patientLocation: patient.location,
            provider: provider,
          ),
          const SizedBox(height: 12),

          // 2nd Hop Indirect Routes
          _buildSecondHopRow(
            items: secondaryTransitLinks,
            provider: provider,
          ),
        ],
      ),
    );
  }

  Widget _buildFirstHopRow({
    required List<String> items,
    required String patientLocation,
    required GraphProvider provider,
  }) {
    final displayLocation = patientLocation.replaceAll('City of ', '').toUpperCase();
    if (items.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DIRECT SPREAD FROM $displayLocation (1ST HOP)', style: const TextStyle(color: Colors.white24, fontSize: 8)),
          const SizedBox(height: 4),
          const Text('No direct vectors mapped. Establish transit routes above.', style: TextStyle(color: Colors.white24, fontSize: 9, fontStyle: FontStyle.italic)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('DIRECT SPREAD FROM $displayLocation (1ST HOP)', style: const TextStyle(color: Colors.orangeAccent, fontSize: 8, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: items.map((city) => Container(
            padding: const EdgeInsets.only(left: 8, right: 6, top: 4, bottom: 4),
            decoration: BoxDecoration(
              color: Colors.orangeAccent.withOpacity(0.04),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.orangeAccent.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(city.replaceAll('City of ', ''), style: const TextStyle(color: Colors.orangeAccent, fontSize: 9, fontWeight: FontWeight.bold)),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (dialogCtx) => AlertDialog(
                        backgroundColor: const Color(0xFF0F0F0F),
                        title: const Row(
                          children: [
                            Icon(Icons.link_off, color: Colors.redAccent, size: 18),
                            SizedBox(width: 8),
                            Text('SEVER TRANSIT CORRIDOR', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        content: Text(
                          'Are you sure you want to sever the transit route between "$patientLocation" and "$city"?\n\nThis will instantly remove this node from the active exposure simulation.',
                          style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(dialogCtx, false), child: const Text('CANCEL', style: TextStyle(color: Colors.white38))),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(dialogCtx, true),
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                            child: const Text('SEVER ROUTE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      await provider.deleteConnection(patientLocation, city);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Transit connection between $patientLocation and $city severed.'),
                            backgroundColor: Colors.redAccent,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                  child: Icon(Icons.close, color: Colors.orangeAccent.withOpacity(0.6), size: 10),
                ),
              ],
            ),
          )).toList(),
        ),
      ],
    );
  }

  Widget _buildSecondHopRow({
    required List<Map<String, String>> items,
    required GraphProvider provider,
  }) {
    if (items.isEmpty) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('FURTHER SPREAD PATHWAYS (2ND HOP)', style: TextStyle(color: Colors.white24, fontSize: 8)),
          const SizedBox(height: 4),
          const Text('No further spread pathways mapped. Add connections to 1st-hop cities.', style: TextStyle(color: Colors.white24, fontSize: 9, fontStyle: FontStyle.italic)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('FURTHER SPREAD PATHWAYS (2ND HOP)', style: TextStyle(color: Colors.yellowAccent, fontSize: 8, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: items.map((link) {
            final city = link['city']!;
            final fromCity = link['from']!;
            return Container(
              padding: const EdgeInsets.only(left: 8, right: 6, top: 4, bottom: 4),
              decoration: BoxDecoration(
                color: Colors.yellowAccent.withOpacity(0.04),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.yellowAccent.withOpacity(0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${city.replaceAll('City of ', '')} (via ${fromCity.replaceAll('City of ', '')})', 
                    style: const TextStyle(color: Colors.yellowAccent, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (dialogCtx) => AlertDialog(
                          backgroundColor: const Color(0xFF0F0F0F),
                          title: const Row(
                            children: [
                              Icon(Icons.link_off, color: Colors.redAccent, size: 18),
                              SizedBox(width: 8),
                              Text('SEVER TRANSIT CORRIDOR', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          content: Text(
                            'Are you sure you want to sever the transit route between "$fromCity" and "$city"?\n\nThis will instantly remove this 2nd-hop node from the active exposure simulation.',
                            style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(dialogCtx, false), child: const Text('CANCEL', style: TextStyle(color: Colors.white38))),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(dialogCtx, true),
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                              child: const Text('SEVER ROUTE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      );

                      if (confirm == true) {
                        await provider.deleteConnection(fromCity, city);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Transit connection between $fromCity and $city severed.'),
                              backgroundColor: Colors.redAccent,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
                    child: Icon(Icons.close, color: Colors.yellowAccent.withOpacity(0.6), size: 10),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
