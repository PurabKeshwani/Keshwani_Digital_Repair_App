import 'package:flutter/material.dart';
import '../../models/service_center_model.dart';

class ServiceCenterSheetContent extends StatefulWidget {
  final ScrollController scrollController;
  final List<ServiceCenterModel> centers;
  final VoidCallback onAdd;
  final ValueChanged<String> onSelect;

  const ServiceCenterSheetContent({
    super.key,
    required this.scrollController,
    required this.centers,
    required this.onAdd,
    required this.onSelect,
  });

  @override
  State<ServiceCenterSheetContent> createState() =>
      _ServiceCenterSheetContentState();
}

class _ServiceCenterSheetContentState extends State<ServiceCenterSheetContent> {
  final _searchController = TextEditingController();
  List<ServiceCenterModel> _filteredCenters = [];

  @override
  void initState() {
    super.initState();
    _filteredCenters = widget.centers;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant ServiceCenterSheetContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.centers != widget.centers) {
      _onSearchChanged(); // Re-filter if lists update
    }
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredCenters = widget.centers;
      } else {
        _filteredCenters = widget.centers
            .where((c) => c.name.toLowerCase().contains(query))
            .toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Define a list of smooth gradients or colors for variety
    final List<List<Color>> gradients = [
      [Colors.blueAccent, Colors.blue],
      [Colors.purpleAccent, Colors.purple],
      [Colors.orangeAccent, Colors.orange],
      [Colors.tealAccent, Colors.teal],
      [Colors.pinkAccent, Colors.pink],
      [Colors.indigoAccent, Colors.indigo],
    ];

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          const Text(
            'SELECT SERVICE CENTER',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 20),

          // Search Bar
          TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search...',
              hintStyle: TextStyle(color: Colors.grey.shade600),
              prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            ),
          ),
          const SizedBox(height: 24),

          // Flow / Wrap Layout
          Expanded(
            child: SingleChildScrollView(
              controller: widget.scrollController,
              child: _filteredCenters.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 48.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_off,
                              size: 48,
                              color: Colors.white.withOpacity(0.1),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No centers found',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                            if (_searchController.text.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              TextButton.icon(
                                onPressed: widget.onAdd,
                                icon: const Icon(Icons.add),
                                label: const Text("Create New"),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 12, // Horizontal gap
                        runSpacing: 12, // Vertical gap
                        alignment: WrapAlignment.start,
                        children: [
                          // Add New Button (Distinct Style)
                          InkWell(
                            onTap: widget.onAdd,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Theme.of(context).primaryColor,
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                color: Theme.of(
                                  context,
                                ).primaryColor.withOpacity(0.1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add,
                                    color: Theme.of(context).primaryColor,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "ADD NEW",
                                    style: TextStyle(
                                      color: Theme.of(context).primaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Center Items
                          ..._filteredCenters.map((center) {
                            final gradient =
                                gradients[(center.name.length) %
                                    gradients.length];
                            return InkWell(
                              onTap: () => widget.onSelect(center.name),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      gradient[0].withOpacity(0.8),
                                      gradient[1],
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: gradient[1].withOpacity(0.3),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  center.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
