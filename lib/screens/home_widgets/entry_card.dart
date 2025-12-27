import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/entry_model.dart';

class EntryCard extends StatefulWidget {
  final EntryModel entry;
  final bool isReadOnly;
  final VoidCallback? onLongPress;

  const EntryCard({
    super.key,
    required this.entry,
    this.isReadOnly = false,
    this.onLongPress,
  });

  @override
  State<EntryCard> createState() => _EntryCardState();
}

class _EntryCardState extends State<EntryCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final primaryOrange = Theme.of(context).primaryColor;
    final deviceDisplay = widget.entry.deviceType == 'Other'
        ? (widget.entry.customDeviceName ?? 'Other Device')
        : widget.entry.deviceType;
    final cardColor = Theme.of(context).colorScheme.surface;

    return GestureDetector(
      onLongPress: widget.onLongPress,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: widget.isReadOnly
                ? Colors.white.withOpacity(0.1)
                : Colors.white.withOpacity(0.05),
          ),
          boxShadow: widget.isReadOnly
              ? []
              : [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 4,
                child: Container(
                  color: widget.isReadOnly ? Colors.grey : primaryOrange,
                ),
              ),
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                widget.entry.customerName.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: widget.isReadOnly
                                    ? Colors.white.withOpacity(0.1)
                                    : primaryOrange.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: widget.isReadOnly
                                      ? Colors.transparent
                                      : primaryOrange.withOpacity(0.3),
                                ),
                              ),
                              child: Text(
                                deviceDisplay.toUpperCase(),
                                style: TextStyle(
                                  color: widget.isReadOnly
                                      ? Colors.grey
                                      : primaryOrange,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            if (widget.entry.isWarranty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.deepPurple.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.deepPurpleAccent.withOpacity(
                                      0.5,
                                    ),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.verified,
                                  size: 12,
                                  color: Colors.deepPurpleAccent,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (widget.entry.issue != null &&
                            widget.entry.issue!.isNotEmpty) ...[
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _isExpanded = !_isExpanded;
                              });
                            },
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    widget.entry.issue!,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.9),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: _isExpanded ? null : 1,
                                    overflow: _isExpanded
                                        ? TextOverflow.visible
                                        : TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],

                        if (widget.entry.accessories != null &&
                            widget.entry.accessories!.isNotEmpty) ...[
                          Row(
                            children: [
                              Icon(Icons.cable, size: 14, color: primaryOrange),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  widget.entry.accessories!.toUpperCase(),
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Combined Status Row (Sent/Received) inside body
                        if (widget.entry.repairStage == 'at_center' ||
                            widget.entry.repairStage == 'received_back') ...[
                          Row(
                            children: [
                              if (widget.entry.repairStage == 'at_center') ...[
                                const Icon(
                                  Icons.store_mall_directory,
                                  size: 14,
                                  color: Colors.deepPurpleAccent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'At ${widget.entry.centerName?.toUpperCase() ?? "Center"}',
                                    style: const TextStyle(
                                      color: Colors.deepPurpleAccent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ] else if (widget.entry.repairStage ==
                                  'received_back') ...[
                                Icon(
                                  widget.entry.warrantyOutcome == 'replaced'
                                      ? Icons.check_circle_outline
                                      : (widget.entry.warrantyOutcome ==
                                                'rejected'
                                            ? Icons.highlight_off
                                            : Icons.build_circle_outlined),
                                  size: 14,
                                  color:
                                      widget.entry.warrantyOutcome == 'replaced'
                                      ? Colors.green
                                      : (widget.entry.warrantyOutcome ==
                                                'rejected'
                                            ? Colors.red
                                            : Colors.orange),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Received: ${widget.entry.warrantyOutcome?.toUpperCase() ?? "Returned"}',
                                    style: TextStyle(
                                      color:
                                          widget.entry.warrantyOutcome ==
                                              'replaced'
                                          ? Colors.green
                                          : (widget.entry.warrantyOutcome ==
                                                    'rejected'
                                                ? Colors.red
                                                : Colors.orange),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],

                        Row(
                          children: [
                            Icon(
                              Icons.access_time_filled,
                              size: 14,
                              color: Colors.grey.shade600,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              DateFormat(
                                'MMM d, h:mm a',
                              ).format(widget.entry.timestamp).toUpperCase(),
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 11,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const Spacer(),
                            if (widget.entry.estimatedPrice != null) ...[
                              Text(
                                '₹${widget.entry.estimatedPrice!.toInt()}',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Monospace',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 1,
                                height: 12,
                                color: Colors.white.withOpacity(0.1),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.person_pin,
                                    size: 12,
                                    color: Colors.grey.shade500,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    ': ${widget.entry.addedBy.toUpperCase()}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey.shade500,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
