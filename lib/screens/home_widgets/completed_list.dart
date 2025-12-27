import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/entry_model.dart';
import '../../providers/entry_provider.dart';
import '../../widgets/grouped_entry_list.dart';
import 'empty_state.dart';
import 'entry_card.dart';

class CompletedList extends StatelessWidget {
  final String searchQuery;
  final DateTimeRange? selectedDateRange;
  final ValueChanged<EntryModel> onShowContact;
  final ValueChanged<EntryModel> onDoubleTap;

  const CompletedList({
    super.key,
    required this.searchQuery,
    this.selectedDateRange,
    required this.onShowContact,
    required this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<EntryProvider>(context);
    final allCompleted = provider.completedEntries;
    final primaryOrange = Theme.of(context).primaryColor;

    final entries = allCompleted.where((e) {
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
      if (q.isEmpty) return true;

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
                  icon: Icons.task_alt,
                  message: 'No matching history',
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
            child: Dismissible(
              key: Key(entry.id),
              direction: DismissDirection.endToStart,
              background: Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: primaryOrange.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primaryOrange),
                ),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'MOVE TO PENDING',
                      style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                    SizedBox(width: 12),
                    Icon(Icons.undo, color: Colors.black, size: 28),
                  ],
                ),
              ),
              onDismissed: (direction) {
                provider.markAsPending(entry.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${entry.customerName} moved back to Pending',
                    ),
                    backgroundColor: primaryOrange,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
              child: EntryCard(
                entry: entry,
                isReadOnly: true,
                onLongPress: () => onShowContact(entry),
              ),
            ),
          );
        },
      ),
    );
  }
}
