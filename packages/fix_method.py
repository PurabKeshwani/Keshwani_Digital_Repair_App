
import os

file_path = r"d:\keshwani_digital\lib\screens\home_screen.dart"

new_code = r"""
  Future<void> _showPrinterSelectionDialog(
      BuildContext context, EntryModel entry) async {
    // 1. Permission Check
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();

    if (statuses.values.every((status) => status.isGranted)) {
      if (!mounted) return;

      // Show Loading / Scanning
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: CircularProgressIndicator()),
      );

      final printingService = PrintingService();
      List<PrinterDevice> devices = [];

      try {
        devices = await printingService.getBondedDevices();
      } catch (e) {
        print("Error scanning: $e");
      }

      if (!mounted) return;
      Navigator.pop(context); // Close loading

      if (devices.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No paired devices found')),
          );
        }
        return;
      }

      // Show Preview & Print Dialog with found devices
      await showDialog(
        context: context,
        builder: (ctx) => _PrintPreviewDialog(
          devices: devices,
          entry: entry,
        ),
      );
    } else {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Permission Required'),
            content: const Text(
              'Bluetooth and Location permissions are needed to connect to the printer.',
            ),
            actions: [
              TextButton(
                onPressed: () => openAppSettings(),
                child: const Text('SETTINGS'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CANCEL'),
              ),
            ],
          ),
        );
      }
    }
  }
}
"""

try:
    with open(file_path, "r", encoding="utf-8") as f:
        lines = f.readlines()

    start_idx = -1
    end_idx = -1

    for i, line in enumerate(lines):
        if "void _showPrinterSelectionDialog(EntryModel entry) async {" in line:
            start_idx = i
        if "class _PendingList extends StatelessWidget {" in line:
            end_idx = i
            break
            
    if start_idx != -1 and end_idx != -1:
        # Keep lines before start_idx
        # Insert new_code
        # Keep lines from end_idx onwards
        
        new_lines = lines[:start_idx]
        new_lines.append(new_code)
        new_lines.append("\n\n") 
        new_lines.extend(lines[end_idx:])
        
        with open(file_path, "w", encoding="utf-8") as f:
            f.writelines(new_lines)
            
        print("Successfully replaced method.")
    else:
        print(f"Could not find start or end markers. Start: {start_idx}, End: {end_idx}")

except Exception as e:
    print(f"Error: {e}")
