import 'package:flutter/material.dart';
import '../../models/entry_model.dart';
import '../../services/printing_service.dart';
import 'print_preview_dialog.dart';

class PrinterSelectionDialog extends StatefulWidget {
  final List<PrinterDevice> devices;
  final EntryModel? entry; // Nullable for Connect-Only mode

  const PrinterSelectionDialog({super.key, required this.devices, this.entry});

  @override
  State<PrinterSelectionDialog> createState() => _PrinterSelectionDialogState();
}

class _PrinterSelectionDialogState extends State<PrinterSelectionDialog> {
  bool _isPrinting = false;

  Future<void> _handlePrint(PrinterDevice device) async {
    setState(() => _isPrinting = true);

    try {
      final service = PrintingService();

      // Show printing snackbar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.entry != null
                  ? 'Connecting & Predicting...'
                  : 'Connecting...',
            ),
            duration: const Duration(milliseconds: 1500),
          ),
        );
      }

      // Connect to printer
      final success = await service.connect(device);

      if (success) {
        if (mounted) {
          Navigator.pop(context); // Close dialog on success

          if (widget.entry != null) {
            // After connection, show preview for printing
            showDialog(
              context: context,
              builder: (ctx) => PrintPreviewDialog(entry: widget.entry!),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Printer Connected'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } else {
        throw "Failed to connect";
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connection failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      title: const Text(
        'Select Printer',
        style: TextStyle(color: Colors.white),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: widget.devices.length,
          separatorBuilder: (config, index) =>
              const Divider(color: Colors.white10),
          itemBuilder: (context, index) {
            final device = widget.devices[index];
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.print, color: Colors.blueAccent),
              title: Text(
                device.name.isEmpty ? 'Unknown Device' : device.name,
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                device.address,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 12,
                ),
              ),
              trailing: _isPrinting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(
                      Icons.arrow_forward_ios,
                      color: Colors.white54,
                      size: 16,
                    ),
              onTap: _isPrinting ? null : () => _handlePrint(device),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isPrinting ? null : () => Navigator.pop(context),
          child: const Text('CANCEL'),
        ),
      ],
    );
  }
}
