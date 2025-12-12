import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/entry_model.dart';

class GroupedEntryList extends StatelessWidget {
  final List<EntryModel> entries;
  final Widget Function(BuildContext, EntryModel) itemBuilder;
  final ScrollController? scrollController;

  const GroupedEntryList({
    super.key,
    required this.entries,
    required this.itemBuilder,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    // 1. Sort entries by date (newest first)
    final sortedEntries = List<EntryModel>.from(entries);
    sortedEntries.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // 2. Build list with headers
    final List<Widget> listItems = [];
    String? lastDate;

    for (final entry in sortedEntries) {
      final entryDate = _formatDate(entry.timestamp);

      if (lastDate != entryDate) {
        listItems.add(_DateHeader(dateLabel: entryDate));
        lastDate = entryDate;
      }

      listItems.add(itemBuilder(context, entry));
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(12),
      itemCount: listItems.length,
      itemBuilder: (context, index) => listItems[index],
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final checkDate = DateTime(date.year, date.month, date.day);

    if (checkDate == today) {
      return 'TODAY';
    } else if (checkDate == yesterday) {
      return 'YESTERDAY';
    } else {
      return DateFormat('MMM d, yyyy').format(date).toUpperCase();
    }
  }
}

class _DateHeader extends StatelessWidget {
  final String dateLabel;

  const _DateHeader({required this.dateLabel});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Text(
              dateLabel,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Divider(color: Colors.white.withOpacity(0.05), thickness: 1),
          ),
        ],
      ),
    );
  }
}
