import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../injection_container.dart' as di;
import '../../../../core/neo4j/neo4j_client.dart';
import '../../domain/entities/graph_node.dart';
import '../providers/graph_provider.dart';
import '../widgets/graph_canvas.dart';
import '../widgets/cyber_login_overlay.dart';
import 'second_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _uriController = TextEditingController(text: 'bolt://127.0.0.1:7687');
  final _userController = TextEditingController(text: 'neo4j');
  final _passController = TextEditingController(text: 'Password123');

  // Controllers for adding locations
  final _locNameController = TextEditingController();
  final _locPopController = TextEditingController();
  final _locHouseholdsController = TextEditingController();
  String _selectedCategory = 'City';
  String _selectedRegionName = 'NATIONAL CAPITAL REGION (NCR)';


  // Search input state
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _setupAndFetch();
  }

  Future<void> _setupAndFetch() async {
    try {
      await di.sl<Neo4jClient>().connect(
        uri: _uriController.text,
        username: _userController.text,
        password: _passController.text,
      );
      if (mounted) {
        final provider = context.read<GraphProvider>();
        await provider.fetchGraph();
        await provider.fetchPatients();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Neo4j Auth Failed: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _showSettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F0F0F),
        title: const Text('DATABASE GATEWAY SETTINGS', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTextField(_uriController, 'URI CONNECTION STRING'),
            const SizedBox(height: 16),
            _buildTextField(_userController, 'DATABASE USERNAME'),
            const SizedBox(height: 16),
            _buildTextField(_passController, 'DATABASE ACCESS PASSKEY', isPassword: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text('DISMISS', style: TextStyle(color: Colors.white38))
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _setupAndFetch();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.tealAccent),
            child: const Text('CONNECT', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, {bool isPassword = false}) {
    return TextField(
      controller: controller,
      obscureText: isPassword,
      style: const TextStyle(color: Colors.white, fontSize: 13, fontFamily: 'monospace'),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1.0),
        filled: true,
        fillColor: Colors.white.withOpacity(0.02),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
        focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.tealAccent)),
      ),
    );
  }

  // --- CRUD DIALOGS ---

  void _showAddLocationDialog(GraphProvider provider) {
    _locNameController.clear();
    _locPopController.clear();
    _locHouseholdsController.clear();
    _selectedCategory = 'City';
    
    // Extract unique regions, default NCR
    final regions = provider.regionNames.where((r) => r != 'All').toList();
    if (regions.isNotEmpty) {
      _selectedRegionName = regions.first;
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0A0A0A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.tealAccent.withOpacity(0.2)),
          ),
          title: const Text('CREATE TRANSMISSION NODE', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTextField(_locNameController, 'LOCATION NAME (e.g. City of Manila)'),
                const SizedBox(height: 14),
                _buildTextField(_locPopController, 'TOTAL POPULATION'),
                const SizedBox(height: 14),
                _buildTextField(_locHouseholdsController, 'NUMBER OF HOUSEHOLDS'),
                const SizedBox(height: 14),
                
                // Category Picker
                DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  dropdownColor: const Color(0xFF0F0F0F),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'LOCATION CATEGORY', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
                  items: ['City', 'Municipality', 'District'].map((cat) => DropdownMenuItem(value: cat, child: Text(cat.toUpperCase()))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => _selectedCategory = val);
                  },
                ),
                const SizedBox(height: 14),

                // Region Picker
                DropdownButtonFormField<String>(
                  value: _selectedRegionName,
                  dropdownColor: const Color(0xFF0F0F0F),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'PARENT REGIONAL HUB', labelStyle: TextStyle(color: Colors.white38, fontSize: 10)),
                  items: regions.map((reg) => DropdownMenuItem(value: reg, child: Text(reg))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => _selectedRegionName = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('DISCARD', style: TextStyle(color: Colors.white38))),
            ElevatedButton(
              onPressed: () {
                final name = _locNameController.text;
                final pop = int.tryParse(_locPopController.text) ?? 0;
                final house = int.tryParse(_locHouseholdsController.text) ?? 0;
                
                if (name.isNotEmpty) {
                  provider.addLocation(
                    name: name,
                    population: pop,
                    households: house,
                    category: _selectedCategory,
                    regionName: _selectedRegionName,
                  );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Node Created: $name added to Neo4j database.'), backgroundColor: Colors.tealAccent, behavior: SnackBarBehavior.floating),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.tealAccent),
              child: const Text('ESTABLISH NODE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GraphProvider>();

    return CyberLoginOverlay(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EPI-SHIELD COMMAND PLATFORM', style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold, fontSize: 15)),
          backgroundColor: Colors.black,
          elevation: 0,
          leading: const Padding(
            padding: EdgeInsets.all(12.0),
            child: Icon(Icons.security, color: Colors.redAccent),
          ),
          actions: [
            // Outbreak Simulator redirection
            IconButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SecondPage())),
              icon: const Row(
                children: [
                  Icon(Icons.biotech, color: Colors.redAccent, size: 20),
                  SizedBox(width: 4),
                  Text('SIMULATOR', style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                  SizedBox(width: 8),
                ],
              ),
            ),
            IconButton(onPressed: _showSettings, icon: const Icon(Icons.settings, color: Colors.white38)),
            IconButton(
              onPressed: () => provider.logout(),
              icon: const Icon(Icons.logout, color: Colors.white38),
              tooltip: 'Secure Logout',
            ),
            IconButton(
              onPressed: _setupAndFetch,
              icon: const Icon(Icons.refresh, color: Colors.tealAccent),
            ),
          ],
        ),
        body: provider.isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.tealAccent))
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // LEFT COLUMN: Interactive Visual Canvas (Large portion)
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'ACTIVE GEOSPATIAL TRANS-MISSION GRAPH',
                                style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.tealAccent.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: Colors.tealAccent.withOpacity(0.2)),
                                ),
                                child: Row(
                                  children: [
                                    const CircleAvatar(backgroundColor: Colors.tealAccent, radius: 4),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${provider.nodes.where((n) => n.labels.contains("Location")).length} Cities Loaded',
                                      style: const TextStyle(color: Colors.tealAccent, fontSize: 10, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.redAccent.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: Colors.redAccent.withOpacity(0.2)),
                                ),
                                child: Row(
                                  children: [
                                    const CircleAvatar(backgroundColor: Colors.redAccent, radius: 4),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${provider.patients.length} Active Hotspots',
                                      style: const TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              InkWell(
                                onTap: () => provider.setFocusActiveOutbreaks(!provider.focusActiveOutbreaks),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: provider.focusActiveOutbreaks 
                                        ? Colors.orangeAccent.withOpacity(0.15) 
                                        : Colors.white.withOpacity(0.02),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: provider.focusActiveOutbreaks 
                                          ? Colors.orangeAccent.withOpacity(0.6) 
                                          : Colors.white.withOpacity(0.1),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        provider.focusActiveOutbreaks ? Icons.radar : Icons.bubble_chart, 
                                        color: provider.focusActiveOutbreaks ? Colors.orangeAccent : Colors.white60, 
                                        size: 10,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        provider.focusActiveOutbreaks ? 'ISOLATE OUTBREAK CHAIN: ON' : 'ISOLATE OUTBREAK CHAIN',
                                        style: TextStyle(
                                          color: provider.focusActiveOutbreaks ? Colors.orangeAccent : Colors.white60, 
                                          fontSize: 9, 
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          
                          // Canvas
                          Expanded(
                            child: GraphCanvas(
                              nodes: provider.filteredNodes,
                              relationships: provider.relationships,
                              patients: provider.patients,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),

                    // RIGHT COLUMN: Analytics, Seeding, backup, Filters (Side Panel)
                    SizedBox(
                      width: 380,
                      child: ListView(
                        children: [
                          _buildCommandControlPanel(provider),
                          const SizedBox(height: 16),
                          _buildEpidemiologicalDashboard(provider),
                          const SizedBox(height: 16),
                          _buildDatabaseInfoCard(provider.stats),
                          const SizedBox(height: 16),
                          _buildSearchAndFilterCard(provider),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildCommandControlPanel(GraphProvider provider) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('SYSTEM OPERATIONS CONSOLE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
          const Divider(height: 24, color: Colors.white10),
          
          // Create Actions
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showAddLocationDialog(provider),
              icon: const Icon(Icons.add_location, size: 16, color: Colors.black),
              label: const Text('ADD CITY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.tealAccent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Dangerous Operations Reset
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    backgroundColor: const Color(0xFF0F0F0F),
                    title: const Text('CONFIRM SIMULATOR RESET', style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.bold)),
                    content: const Text('This will wipe all active Outbreak Patients and CONNECTED_TO transit relationships. Proceed?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                        child: const Text('RESET', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await provider.resetDatabase();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Simulator Reset Complete.'), backgroundColor: Colors.redAccent),
                    );
                  }
                }
              },
              icon: const Icon(Icons.delete_sweep_outlined, size: 14, color: Colors.redAccent),
              label: const Text('RESET OUTBREAK DATABASE', style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Colors.redAccent.withOpacity(0.3)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEpidemiologicalDashboard(GraphProvider provider) {
    // Calculate simple health metrics based on active patients
    final activeCases = provider.patients.length;
    
    String riskLevel = 'LOW';
    Color riskColor = Colors.greenAccent;
    if (activeCases > 0 && activeCases <= 2) {
      riskLevel = 'MODERATE';
      riskColor = Colors.amberAccent;
    } else if (activeCases > 2 && activeCases <= 5) {
      riskLevel = 'HIGH EXPOSURE';
      riskColor = Colors.orangeAccent;
    } else if (activeCases > 5) {
      riskLevel = 'CRITICAL OUTBREAK';
      riskColor = Colors.redAccent;
    }

    // Total population affected sum
    int totalAtRisk = 0;
    for (var p in provider.patients) {
      totalAtRisk += p.impact;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('EPIDEMIOLOGICAL CONTROL HUB', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
          const Divider(height: 24, color: Colors.white10),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ALERT THREAT LEVEL', style: TextStyle(color: Colors.white38, fontSize: 9)),
                  const SizedBox(height: 4),
                  Text(riskLevel, style: TextStyle(color: riskColor, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: riskColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(Icons.warning, color: riskColor, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          Row(
            children: [
              Expanded(
                child: _buildMetricItem(
                  'People at Risk', 
                  totalAtRisk >= 1000000 
                      ? '${(totalAtRisk / 1000000).toStringAsFixed(2)}M' 
                      : (totalAtRisk >= 1000 ? '${(totalAtRisk / 1000).toStringAsFixed(1)}K' : totalAtRisk.toString()), 
                  Icons.group, 
                  Colors.redAccent
                ),
              ),
              Expanded(
                child: _buildMetricItem('Outbreak Zones', '$activeCases Cities', Icons.location_history, Colors.orangeAccent),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem(String title, String val, IconData icon, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.white38, size: 12),
            const SizedBox(width: 4),
            Text(title, style: const TextStyle(color: Colors.white38, fontSize: 10)),
          ],
        ),
        const SizedBox(height: 6),
        Text(val, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildDatabaseInfoCard(Map<String, dynamic> stats) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('NEO4J METRICS INDEX', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
          const Divider(height: 24, color: Colors.white10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatItem('Database name', stats['database'].toString(), Icons.storage),
              _buildStatItem('Nodes total', stats['nodes'].toString(), Icons.lens),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatItem('Relationships total', stats['relationships'].toString(), Icons.timeline),
              _buildStatItem('Labels found', stats['labels'].length.toString(), Icons.label),
            ],
          ),
          const SizedBox(height: 16),
          const Text('ACTIVE DATABASE SCHEMAS:', style: TextStyle(color: Colors.white38, fontSize: 9)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: (stats['labels'] as List).map((label) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.tealAccent.withOpacity(0.05),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.tealAccent.withOpacity(0.15)),
              ),
              child: Text(label.toString().toUpperCase(), style: const TextStyle(color: Colors.tealAccent, fontSize: 9, fontWeight: FontWeight.bold)),
            )).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 11, color: Colors.white38),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
          ],
        ),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildSearchAndFilterCard(GraphProvider provider) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('FILTER TRANSMISSION GRAPH', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
          const Divider(height: 24, color: Colors.white10),
          
          GestureDetector(
            onTap: () => provider.setFocusActiveOutbreaks(!provider.focusActiveOutbreaks),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: provider.focusActiveOutbreaks 
                    ? Colors.redAccent.withOpacity(0.15) 
                    : Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: provider.focusActiveOutbreaks 
                      ? Colors.redAccent 
                      : Colors.white.withOpacity(0.1),
                  width: 1.5,
                ),
                boxShadow: provider.focusActiveOutbreaks ? [
                  BoxShadow(
                    color: Colors.redAccent.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ] : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    provider.focusActiveOutbreaks ? Icons.radar : Icons.bubble_chart, 
                    color: provider.focusActiveOutbreaks ? Colors.redAccent : Colors.white60, 
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    provider.focusActiveOutbreaks ? 'SHOWING OUTBREAK ONLY' : 'ISOLATE OUTBREAK TRAJECTORY',
                    style: TextStyle(
                      color: provider.focusActiveOutbreaks ? Colors.redAccent : Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // Search input
          TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white, fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Search city or class...',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 16),
              filled: true,
              fillColor: Colors.black,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.white.withOpacity(0.05))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.tealAccent)),
            ),
            onChanged: (val) => provider.setSearchQuery(val),
          ),
          const SizedBox(height: 16),

          // Region Dropdown filter
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: provider.selectedRegionFilter,
            dropdownColor: const Color(0xFF0F0F0F),
            style: const TextStyle(color: Colors.white, fontSize: 12),
            decoration: const InputDecoration(
              labelText: 'REGIONAL SUB-GRID FILTER',
              labelStyle: TextStyle(color: Colors.white38, fontSize: 8),
              filled: true,
              fillColor: Colors.black,
            ),
            items: provider.regionNames.map((r) => DropdownMenuItem(
              value: r, 
              child: Text(
                r.replaceAll('NATIONAL CAPITAL REGION ', ''),
                overflow: TextOverflow.ellipsis,
              ),
            )).toList(),
            onChanged: (val) {
              if (val != null) provider.setSelectedRegionFilter(val);
            },
          ),
        ],
      ),
    );
  }
}
