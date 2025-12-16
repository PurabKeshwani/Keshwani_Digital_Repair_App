class _PrintPreviewDialog extends StatefulWidget {
  final List<PrinterDevice> devices;
  final EntryModel entry;

  const _PrintPreviewDialog({
    Key? key,
    required this.devices,
    required this.entry,
  }) : super(key: key);

  @override
  State<_PrintPreviewDialog> createState() => _PrintPreviewDialogState();
}

class _PrintPreviewDialogState extends State<_PrintPreviewDialog> {
  PrinterDevice? _selectedDevice;
  bool _isPrinting = false;
  final ScreenshotController _screenshotController = ScreenshotController();

  @override
  void initState() {
    super.initState();
    if (widget.devices.isNotEmpty) {
      _selectedDevice = widget.devices.first;
    }
  }

  Future<void> _handlePrint() async {
    if (_selectedDevice == null) return;

    setState(() => _isPrinting = true);

    try {
      final service = PrintingService();

      // Capture the widget as image
      final Uint8List? imageBytes = await _screenshotController
          .captureFromWidget(
            EntryLabelWidget(entry: widget.entry),
            delay: const Duration(milliseconds: 100),
            pixelRatio: 2.0,
          );

      if (imageBytes != null) {
        await service.connect(_selectedDevice!);
        await service.printLabelImage(imageBytes);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Print sent successfully')),
          );
        }
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Print failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      title: const Text('Print Label', style: TextStyle(color: Colors.white)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<PrinterDevice>(
              value: _selectedDevice,
              dropdownColor: const Color(0xFF2C2C2C),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Select Printer',
                labelStyle: TextStyle(color: Colors.white70),
                border: OutlineInputBorder(),
              ),
              items: widget.devices.map((device) {
                return DropdownMenuItem(
                  value: device,
                  child: Text(
                    device.name.isEmpty ? 'Unknown' : device.name,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (val) => setState(() => _selectedDevice = val),
            ),
            const SizedBox(height: 20),

            const Text(
              'Preview (48x25mm)',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              color: Colors.white,
              child: SizedBox(
                width: 300,
                height: 156,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: EntryLabelWidget(entry: widget.entry),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('CANCEL'),
        ),
        ElevatedButton(
          onPressed: _isPrinting ? null : _handlePrint,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepPurpleAccent,
            foregroundColor: Colors.white,
          ),
          child: _isPrinting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('PRINT'),
        ),
      ],
    );
  }
}
