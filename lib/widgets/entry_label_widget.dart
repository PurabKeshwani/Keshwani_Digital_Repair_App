import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:intl/intl.dart';
import '../models/entry_model.dart';

class EntryLabelWidget extends StatelessWidget {
  final EntryModel entry;

  const EntryLabelWidget({Key? key, required this.entry}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // 48mm x 25mm Label
    // Assuming 203 DPI (8 dots/mm) -> 384x200 dots
    return Container(
      width: 384,
      height: 200,
      color: Colors.white,
      padding: const EdgeInsets.all(8), // Small padding
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: QR Code
          SizedBox(
            width: 140, // Approx 40%
            height: 140,
            child: QrImageView(
              data: "ID:${entry.id}|${entry.customerMobile}",
              version: QrVersions.auto,
              size: 140,
              padding: EdgeInsets.zero,
            ),
          ),

          const SizedBox(width: 10),

          // Right: Details (Side by Side)
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Name
                Text(
                  entry.customerName.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                // Mobile
                Text(
                  entry.customerMobile,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Colors.black,
                  ),
                ),
                // Date
                Text(
                  DateFormat('dd-MM-yy').format(entry.timestamp),
                  style: const TextStyle(fontSize: 16, color: Colors.black),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
