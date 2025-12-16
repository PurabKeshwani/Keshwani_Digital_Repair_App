import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:intl/intl.dart';
import '../models/entry_model.dart';
import 'dart:ui' as ui;
import 'dart:typed_data';

class PrintLabelPreview extends StatelessWidget {
  final EntryModel entry;
  final GlobalKey previewKey;

  const PrintLabelPreview({
    super.key,
    required this.entry,
    required this.previewKey,
  });

  @override
  Widget build(BuildContext context) {
    // Mapping Data
    final name = entry.customerName;
    final mobile = entry.customerMobile;
    final date = DateFormat('dd-MM-yy').format(entry.timestamp);

    return Container(
      width: 400, // Exact same as example
      height: 200, // Exact same as example
      color: Colors.white,
      child: RepaintBoundary(
        key: previewKey,
        child: ClipRect(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(10), // Exact same as example
            child: Column(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Name (Bold, Large)
                Text(
                  //comvert to uppercase
                  name.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                    decoration: TextDecoration.none,
                  ),
                  textAlign: TextAlign.center,
                ),
                // Mobile (Bold, Large)
                Text(
                  mobile,
                  style: const TextStyle(
                    fontSize: 20,

                    color: Colors.black,
                    letterSpacing: 2.0,
                    decoration: TextDecoration.none,
                  ),
                  textAlign: TextAlign.center,
                ),
                // Date (Normal, Medium)
                Text(
                  date,
                  style: const TextStyle(
                    fontSize: 17,
                    color: Colors.black,
                    letterSpacing: 2.0,
                    decoration: TextDecoration.none,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
