import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/entry_model.dart';
import '../../providers/entry_provider.dart';
import '../../widgets/grouped_entry_list.dart';
import 'empty_state.dart';
import 'swipeable_entry_card.dart';

class PendingList extends StatelessWidget {
  final String searchQuery;
  final DateTimeRange? selectedDateRange;
  final ValueChanged<EntryModel> onShowContact;
  final ValueChanged<EntryModel> onDoubleTap;

  const PendingList({
    super.key,
    required this.searchQuery,
    this.selectedDateRange,
    required this.onShowContact,
    required this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<EntryProvider>(context);
    final allPending = provider.pendingEntries;

    final entries = allPending.where((e) {
      // Date Range Filter
      if (selectedDateRange != null) {
        final start = DateUtils.dateOnly(selectedDateRange!.start);
        final end = DateUtils.dateOnly(selectedDateRange!.end);
        final date = DateUtils.dateOnly(e.timestamp);

        if (date.isBefore(start) || date.isAfter(end)) {
          return false;
        }
      }

      final q = searchQuery.toLowerCase();
      if (q.isEmpty)
        return true; // Show all if search is empty but date matches

      return e.customerName.toLowerCase().contains(q) ||
          e.customerMobile.contains(q) ||
          e.deviceType.toLowerCase().contains(q) ||
          (e.customDeviceName?.toLowerCase().contains(q) ?? false) ||
          (e.issue?.toLowerCase().contains(q) ?? false) ||
          (e.accessories?.toLowerCase().contains(q) ?? false) ||
          (e.addedBy.toLowerCase().contains(q)) ||
          (e.estimatedPrice?.toString().contains(q) ?? false);
    }).toList();

    Future<void> _refresh() async {
      await provider.fetchEntries();
    }

    if (entries.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: const EmptyState(
                  icon: Icons.hourglass_empty,
                  message: 'No matching tasks',
                ),
              ),
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: GroupedEntryList(
        entries: entries,
        itemBuilder: (context, entry) {
          return GestureDetector(
            onDoubleTap: () => onDoubleTap(entry),
            child: SwipeableEntryCard(
              entry: entry,
              onLongPress: () => onShowContact(entry),
            ),
          );
        },
      ),
    );
  }
}
