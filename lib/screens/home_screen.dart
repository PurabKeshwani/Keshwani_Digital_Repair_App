import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/printing_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart'; // For kIsWeb

import 'package:intl/intl.dart';
import '../providers/entry_provider.dart';
import '../providers/auth_provider.dart';
import 'add_entry_screen.dart';
import 'edit_options_screen.dart';
import '../models/entry_model.dart';

import 'package:url_launcher/url_launcher.dart';
import '../services/notification_service.dart';

import 'home_widgets/pending_list.dart';
import 'home_widgets/completed_list.dart';
import 'home_widgets/action_button.dart';
import 'home_widgets/service_center_sheet.dart';
import 'home_widgets/printer_selection_dialog.dart';
import 'home_widgets/print_preview_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  final NotificationService _notificationService = NotificationService();
  String _searchQuery = '';
  DateTimeRange? _selectedDateRange;

  @override
  void initState() {
    super.initState();
    // Safe init for printer to avoid release crashes on Android 12+
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initPrinterSafe();
    });

    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
      });
    });
  }

  Future<void> _initPrinterSafe() async {
    try {
      // Check permissions without requesting them immediately (to avoid spamming user)
      // On Android 12+, we need BLUETOOTH_CONNECT.
      // On older versions, BLUETOOTH is normal permission.
      // We only auto-connect if we have permission.
      bool hasPermission = false;
      if (await Permission.bluetoothConnect.status.isGranted) {
        hasPermission = true;
      } else if (await Permission.bluetooth.status.isGranted) {
        hasPermission = true;
      }

      if (hasPermission) {
        final printing = PrintingService();
        printing.init();
        printing.checkConnection();
      } else {
        debugPrint(
          "Skipping auto-connect: Bluetooth permission not granted yet.",
        );
      }
    } catch (e) {
      debugPrint("Printer init error: $e");
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _startSearch() {
    setState(() {
      _isSearching = true;
    });
  }

  void _stopSearch() {
    setState(() {
      _isSearching = false;
      _searchQuery = '';
      _searchController.clear();
      _selectedDateRange = null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _selectedDateRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: Theme.of(context).primaryColor,
              onPrimary: Colors.black,
              surface: const Color(0xFF1E1E1E),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDateRange = picked;
        _isSearching = true; // Ensure searching mode is on
      });
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  Future<void> _openWhatsApp(EntryModel entry) async {
    var number = entry.customerMobile.replaceAll(RegExp(r'\D'), '');
    if (number.length == 10) number = '91$number';

    String message = '';
    if (entry.isCompleted) {
      final price = entry.estimatedPrice?.toInt() ?? 0;
      message =
          "Namaste ${entry.customerName}, aapka device (${entry.deviceType}) repair ho gaya hai. Kripya collect kar lein. - Keshwani Digital";
    } else {
      message =
          "Namaste ${entry.customerName}, aapka device (${entry.deviceType}) receive ho gaya hai. Hum jald hi check karke update denge. - Keshwani Digital";
    }

    final encodedMessage = Uri.encodeComponent(message);
    final Uri launchUri = Uri.parse(
      "https://wa.me/$number?text=$encodedMessage",
    );

    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _showReceiveFromWarrantyDialog(EntryModel entry) async {
    String outcome = 'replaced';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E1E),
            title: const Text(
              'Receive from Warranty',
              style: TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'What was the outcome?',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                _buildRadioOption(
                  'Replaced (New Unit)',
                  'replaced',
                  outcome,
                  (val) => setDialogState(() => outcome = val!),
                ),
                _buildRadioOption(
                  'Repaired (Same Unit)',
                  'repaired',
                  outcome,
                  (val) => setDialogState(() => outcome = val!),
                ),
                _buildRadioOption(
                  'Rejected (Not Solved)',
                  'rejected',
                  outcome,
                  (val) => setDialogState(() => outcome = val!),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CANCEL'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, outcome),
                child: const Text(
                  'RECEIVE',
                  style: TextStyle(color: Colors.green),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (result != null) {
      if (!mounted) return;
      await Provider.of<EntryProvider>(
        context,
        listen: false,
      ).receiveFromWarranty(entry.id, result);

      // WhatsApp Message
      final number = entry.customerMobile.replaceAll(RegExp(r'\D'), '');
      String statusText = result == 'replaced'
          ? 'Replaced (Naya Mila)'
          : (result == 'repaired'
                ? 'Repaired (Ban Gaya)'
                : 'Rejected (Warranty Void)');
      final message =
          "Namaste ${entry.customerName}, aapka device (${entry.deviceType}) replacement se wapas aa gaya hai. Status: $statusText. Kripya collect kar lein. - Keshwani Digital";
      final uri = Uri.parse(
        "https://wa.me/91$number?text=${Uri.encodeComponent(message)}",
      );
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  Widget _buildRadioOption(
    String label,
    String value,
    String groupValue,
    ValueChanged<String?> onChanged,
  ) {
    return RadioListTile<String>(
      title: Text(label, style: const TextStyle(color: Colors.white)),
      value: value,
      groupValue: groupValue,
      onChanged: onChanged,
      activeColor: Colors.deepPurpleAccent,
      contentPadding: EdgeInsets.zero,
    );
  }

  Future<void> _showServiceCenterSelectionSheet(EntryModel entry) async {
    final provider = Provider.of<EntryProvider>(context, listen: false);
    // Ensure centers are fetched
    if (provider.serviceCenters.isEmpty) {
      await provider.fetchServiceCenters();
    }

    if (!mounted) return;

    // 1. Select Service Center
    final selectedCenterName = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return StatefulBuilder(
              builder: (context, setSheetState) {
                return Consumer<EntryProvider>(
                  builder: (context, provider, child) {
                    return ServiceCenterSheetContent(
                      scrollController: scrollController,
                      centers: provider.serviceCenters,
                      onAdd: () => _showAddCenterDialog(context),
                      onSelect: (name) => Navigator.pop(context, name),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );

    if (selectedCenterName != null && mounted) {
      // 2. Ask for Serial Number (hidden/internal field)
      String serialNumber = '';
      final serialController = TextEditingController();

      final shouldSend = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.white.withOpacity(0.1)),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                color: Colors.deepPurpleAccent,
              ),
              SizedBox(width: 12),
              Text(
                'Serial Number',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // const Text(
              //   'Enter device serial number for warranty tracking.',
              //   style: TextStyle(
              //     color: Colors.white70,
              //     fontSize: 13,
              //     height: 1.4,
              //   ),
              // ),
              // const SizedBox(height: 20),
              TextField(
                controller: serialController,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontSize: 16),
                decoration: InputDecoration(
                  labelText: 'Serial Number',
                  labelStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                  hintText: 'e.g. SN-8829-X',
                  hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                  filled: true,
                  fillColor: Colors.black38,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Colors.deepPurpleAccent,
                    ),
                  ),
                ),
                onChanged: (val) => serialNumber = val,
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(foregroundColor: Colors.white54),
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurpleAccent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              child: const Text('CONFIRM & SEND'),
            ),
          ],
        ),
      );

      if (shouldSend == true && mounted) {
        // Send to warranty Logic
        await provider.sendToWarranty(
          entry.id,
          selectedCenterName,
          serialNumber,
        );

        if (!mounted) return;
        // WhatsApp draft
        final number = entry.customerMobile.replaceAll(RegExp(r'\D'), '');
        final message =
            "Namaste ${entry.customerName}, aapka device (${entry.deviceType}) warranty claim ke liye service center bheja ja raha hai. Hum aapko update karenge. - Keshwani Digital";
        final uri = Uri.parse(
          "https://wa.me/91$number?text=${Uri.encodeComponent(message)}",
        );
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }
    }
  }

  void _showAddCenterDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          'Add Service Center',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Center Name (e.g. Nagpur)',
            hintStyle: TextStyle(color: Colors.grey),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.isNotEmpty) {
                try {
                  await Provider.of<EntryProvider>(
                    context,
                    listen: false,
                  ).addServiceCenter(controller.text);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  // Show Error
                }
              }
            },
            child: const Text('ADD'),
          ),
        ],
      ),
    );
  }

  void _showEntryActionSheet(BuildContext context, EntryModel entry) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  entry.customerName.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    letterSpacing: 1.0,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  entry.deviceType.toUpperCase(),
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 12,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (entry.serialNumber != null &&
                    entry.serialNumber!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.confirmation_number,
                          size: 14,
                          color: Colors.white.withOpacity(0.5),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'S/N: ${entry.serialNumber}',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 12,
                            fontFamily: 'Monospace',
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),

                // CONTACT GRID
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ActionButton(
                        icon: Icons.call,
                        label: 'CALL',
                        subLabel: entry.customerMobile,
                        color: Colors.green,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _makePhoneCall(entry.customerMobile);
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ActionButton(
                        icon: Icons.chat_bubble,
                        label: 'WHATSAPP',
                        subLabel: entry.customerMobile,
                        color: Colors.teal,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _openWhatsApp(entry);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // WARRANTY ACTIONS
                if (!entry.isCompleted) ...[
                  if (entry.repairStage == 'in_shop')
                    ActionButton(
                      icon: Icons.local_shipping,
                      label: 'SEND TO WARRANTY',
                      color: Colors.deepPurpleAccent,
                      isFullWidth: true,
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _showServiceCenterSelectionSheet(entry);
                      },
                    ),
                  if (entry.repairStage == 'at_center')
                    ActionButton(
                      icon: Icons.move_to_inbox,
                      label: 'RECEIVE FROM WARRANTY',
                      color: Colors.orangeAccent,
                      isFullWidth: true,
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _showReceiveFromWarrantyDialog(entry);
                      },
                    ),
                  if (entry.repairStage == 'in_shop' ||
                      entry.repairStage == 'at_center')
                    const SizedBox(height: 16),
                ],

                const Divider(color: Colors.white10, height: 32),

                // EDIT ACTION (New)
                ActionButton(
                  icon: Icons.edit_outlined,
                  label: 'EDIT ENTRY',
                  color: Colors.blueAccent,
                  isOutlined: true,
                  isFullWidth: true,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => AddEntryScreen(entry: entry),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),

                // DELETE ACTION
                // -------------------------------------------------------------
                // NEW CODE: Restrict delete to specific users
                // -------------------------------------------------------------
                if (['amit@gmail.com', 'rishabh@gmail.com'].contains(
                  Provider.of<AuthProvider>(
                    context,
                    listen: false,
                  ).currentUser?.email,
                ))
                  ActionButton(
                    icon: Icons.delete_outline,
                    label: 'DELETE ENTRY',
                    color: Colors.red,
                    isOutlined: true,
                    isFullWidth: true,
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      if (!context.mounted) return;

                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          backgroundColor: const Color(0xFF1E1E1E),
                          title: const Text(
                            'Delete Entry?',
                            style: TextStyle(color: Colors.white),
                          ),
                          content: Text(
                            'Permanently delete ${entry.customerName}?\nThis cannot be undone.',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('CANCEL'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text(
                                'DELETE',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          ],
                        ),
                      );

                      if (confirm == true) {
                        if (context.mounted) {
                          try {
                            await Provider.of<EntryProvider>(
                              context,
                              listen: false,
                            ).deleteEntry(entry.id);

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${entry.customerName} deleted',
                                  ),
                                  backgroundColor: Colors.red,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Delete failed: $e'),
                                  backgroundColor: Colors.red,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryOrange = Theme.of(context).primaryColor;
    final userName = Provider.of<AuthProvider>(context).userName.toUpperCase();
    final firstLetter = userName.isNotEmpty ? userName[0] : 'U';

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 60,
          titleSpacing: 24,
          title: _isSearching
              ? Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    cursorColor: primaryOrange,
                    decoration: InputDecoration(
                      hintText: _selectedDateRange != null
                          ? '${DateFormat('d MMM').format(_selectedDateRange!.start)} - ${DateFormat('d MMM').format(_selectedDateRange!.end)}'
                          : 'Search...',
                      hintStyle: TextStyle(
                        color: _selectedDateRange != null
                            ? primaryOrange
                            : Colors.white.withOpacity(0.3),
                        fontSize: 14,
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        color: Colors.white.withOpacity(0.3),
                        size: 18,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      isDense: true,
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.date_range,
                              color: _selectedDateRange != null
                                  ? primaryOrange
                                  : Colors.white.withOpacity(0.3),
                              size: 18,
                            ),
                            onPressed: _pickDate,
                            tooltip: 'Filter by Date Range',
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              color: Colors.white.withOpacity(0.3),
                              size: 18,
                            ),
                            onPressed: _stopSearch,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : Row(
                  children: [
                    // CircleAvatar(
                    //   radius: 20,
                    //   backgroundColor: primaryOrange.withOpacity(0.2),
                    //   child: Text(
                    //     firstLetter,
                    //     style: TextStyle(
                    //       color: primaryOrange,
                    //       fontWeight: FontWeight.bold,
                    //     ),
                    //   ),
                    // ),
                    Image.asset(
                      'assets/logo.png',
                      height: 32,
                      width: 32,
                      fit: BoxFit.cover,
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Welcome back,',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.6),
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          userName,
                          style: const TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
          actions: [
            if (!_isSearching) ...[
              if (kIsWeb)
                IconButton(
                  onPressed: () {
                    Provider.of<EntryProvider>(
                      context,
                      listen: false,
                    ).fetchEntries();
                  },
                  icon: const Icon(
                    Icons.refresh,
                    color: Colors.white,
                    size: 28,
                  ),
                  tooltip: 'Refresh',
                ),
              IconButton(
                onPressed: _startSearch,
                icon: const Icon(Icons.search, color: Colors.white, size: 28),
              ),
              PopupMenuButton(
                icon: const Icon(Icons.settings, color: Colors.white, size: 28),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'printer_connect',
                    child: Row(
                      children: [
                        Icon(Icons.print, color: Colors.blueAccent),
                        SizedBox(width: 8),
                        Text('Connect Printer'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'edit_options',
                    child: Row(
                      children: [
                        Icon(Icons.tune, color: Color(0xFFFF6D00)),
                        SizedBox(width: 8),
                        Text('Edit Options'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'biometric',
                    child: Text('Biometric Settings (Soon)'),
                  ),
                  const PopupMenuItem(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(Icons.logout, color: Colors.black),
                        SizedBox(width: 8),
                        Text('Logout'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'sync_token',
                    child: Text(
                      'Debug: Sync Token',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                ],
                onSelected: (value) async {
                  if (value == 'printer_connect') {
                    _showPrinterManagementDialog(context);
                  } else if (value == 'edit_options') {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const EditOptionsScreen(),
                      ),
                    );
                  } else if (value == 'logout') {
                    Provider.of<AuthProvider>(context, listen: false).signOut();
                  } else if (value == 'sync_token') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Syncing Token...')),
                    );
                    final result = await _notificationService
                        .initNotifications();
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(result)));
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Biometric Settings Coming Soon!'),
                        backgroundColor: primaryOrange,
                      ),
                    );
                  }
                },
              ),
            ],
            const SizedBox(width: 16),
          ],
          bottom: TabBar(
            indicatorColor: primaryOrange,
            indicatorWeight: 3,
            labelColor: primaryOrange,
            unselectedLabelColor: Colors.white.withOpacity(0.4),
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              letterSpacing: 1.0,
            ),
            tabs: [
              Tab(
                text:
                    'PENDING (${Provider.of<EntryProvider>(context).pendingEntries.length})',
              ),
              const Tab(text: 'COMPLETED'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            PendingList(
              searchQuery: _searchQuery,
              selectedDateRange: _selectedDateRange,
              onShowContact: (e) => _showEntryActionSheet(context, e),
              onDoubleTap: (e) => _handleEntryPrint(context, e),
            ),
            CompletedList(
              searchQuery: _searchQuery,
              selectedDateRange: _selectedDateRange,
              onShowContact: (e) => _showEntryActionSheet(context, e),
              onDoubleTap: (e) => _handleEntryPrint(context, e),
            ),
          ],
        ),
        floatingActionButton: !_isSearching
            ? FloatingActionButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const AddEntryScreen(),
                    ),
                  );
                },
                child: const Icon(Icons.add, size: 32),
              )
            : null,
      ),
    );
  }

  Future<void> _showPrinterManagementDialog(BuildContext context) async {
    final service = PrintingService();
    final connectedDevice = service.connectedDevice;
    final isConnected = await service.isConnected;

    if (!mounted) return;

    if (isConnected && connectedDevice != null) {
      // Already Connected State
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text(
            'Printer Status',
            style: TextStyle(color: Colors.white),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 64),
              const SizedBox(height: 16),
              const Text(
                'Connected to:',
                style: TextStyle(color: Colors.white70),
              ),
              Text(
                connectedDevice.name.isEmpty ? 'Unknown' : connectedDevice.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                connectedDevice.address,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 14,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CLOSE'),
            ),
            ElevatedButton(
              onPressed: () async {
                await service.disconnect();
                if (mounted) Navigator.pop(ctx);
                if (mounted) _showPrinterManagementDialog(context); // Refresh
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('DISCONNECT'),
            ),
          ],
        ),
      );
    } else {
      // Not Connected State - Scan & Connect
      await _scanAndSelectPrinter(context);
    }
  }

  // Reusable Scan Logic
  Future<void> _scanAndSelectPrinter(
    BuildContext context, {
    EntryModel? entry,
  }) async {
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
      List<PrinterDevice> devices = []; // Updated type

      try {
        devices = await printingService.getDevices();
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

      // Show Printer Selection Dialog
      await showDialog(
        context: context,
        builder: (ctx) =>
            PrinterSelectionDialog(devices: devices, entry: entry),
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

  // Renamed & Updated Printing Logic
  Future<void> _handleEntryPrint(BuildContext context, EntryModel entry) async {
    final service = PrintingService();
    // Check if already connected
    if (await service.isConnected && service.connectedDevice != null) {
      // Connected: Show Preview
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => PrintPreviewDialog(entry: entry),
      );
    } else {
      // Connect first
      await _scanAndSelectPrinter(context, entry: entry);
    }
  }
}

// Classes extracted to home_widgets
