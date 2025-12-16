import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import 'dart:typed_data';
import '../widgets/print_label_preview.dart';
import '../services/printing_service.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:intl/intl.dart';
import '../providers/entry_provider.dart';
import '../providers/auth_provider.dart';
import 'add_entry_screen.dart';
import '../models/entry_model.dart';
import '../models/service_center_model.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/notification_service.dart';
import '../widgets/grouped_entry_list.dart';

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
                    return _ServiceCenterSheetContent(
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
                      child: _ActionButton(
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
                      child: _ActionButton(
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
                    _ActionButton(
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
                    _ActionButton(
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
                _ActionButton(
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
                  _ActionButton(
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
            _PendingList(
              searchQuery: _searchQuery,
              selectedDateRange: _selectedDateRange,
              onShowContact: (e) => _showEntryActionSheet(context, e),
              onDoubleTap: (e) => _handleEntryPrint(context, e),
            ),
            _CompletedList(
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
            _PrinterSelectionDialog(devices: devices, entry: entry),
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
        builder: (ctx) => _PrintPreviewDialog(entry: entry),
      );
    } else {
      // Connect first
      await _scanAndSelectPrinter(context, entry: entry);
    }
  }
}

class _PendingList extends StatelessWidget {
  final String searchQuery;
  final DateTimeRange? selectedDateRange;
  final ValueChanged<EntryModel> onShowContact;
  final ValueChanged<EntryModel> onDoubleTap; // New Callback

  const _PendingList({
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
                child: const _EmptyState(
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
            child: _SwipeableEntryCard(
              entry: entry,
              onLongPress: () => onShowContact(entry),
            ),
          );
        },
      ),
    );
  }
}

class _CompletedList extends StatelessWidget {
  final String searchQuery;
  final DateTimeRange? selectedDateRange;
  final ValueChanged<EntryModel> onShowContact;
  final ValueChanged<EntryModel> onDoubleTap;

  const _CompletedList({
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
                child: const _EmptyState(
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
              child: _EntryCard(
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

class _SwipeableEntryCard extends StatelessWidget {
  final EntryModel entry;
  final VoidCallback? onLongPress;

  const _SwipeableEntryCard({required this.entry, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<EntryProvider>(context, listen: false);

    return Dismissible(
      key: Key(entry.id),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (direction) async {
        return await showModalBottomSheet<bool>(
          context: context,
          backgroundColor: const Color(0xFF1E1E1E),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (context) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'MARK AS COMPLETE?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Is ${entry.customerName}\'s device ready to deliver?',
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: BorderSide(color: Colors.grey.shade700),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'CANCEL',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'YES, COMPLETE',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        );
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.green.shade900,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green.shade500.withOpacity(0.5)),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade400, size: 28),
            const SizedBox(width: 12),
            Text(
              'COMPLETE',
              style: TextStyle(
                color: Colors.green.shade100,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
      onDismissed: (direction) {
        provider.markAsCompleted(entry.id);
      },
      child: _EntryCard(entry: entry, onLongPress: onLongPress),
    );
  }
}

class _EntryCard extends StatefulWidget {
  final EntryModel entry;
  final bool isReadOnly;
  final VoidCallback? onLongPress;

  const _EntryCard({
    required this.entry,
    this.isReadOnly = false,
    this.onLongPress,
  });

  @override
  State<_EntryCard> createState() => _EntryCardState();
}

class _EntryCardState extends State<_EntryCard> {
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

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: Colors.white.withOpacity(0.1)),
          const SizedBox(height: 16),
          Text(
            message.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withOpacity(0.3),
              fontSize: 14,
              letterSpacing: 2.0,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCenterSheetContent extends StatefulWidget {
  final ScrollController scrollController;
  final List<ServiceCenterModel> centers;
  final VoidCallback onAdd;
  final ValueChanged<String> onSelect;

  const _ServiceCenterSheetContent({
    required this.scrollController,
    required this.centers,
    required this.onAdd,
    required this.onSelect,
  });

  @override
  State<_ServiceCenterSheetContent> createState() =>
      _ServiceCenterSheetContentState();
}

class _ServiceCenterSheetContentState
    extends State<_ServiceCenterSheetContent> {
  final _searchController = TextEditingController();
  List<ServiceCenterModel> _filteredCenters = [];

  @override
  void initState() {
    super.initState();
    _filteredCenters = widget.centers;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant _ServiceCenterSheetContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.centers != widget.centers) {
      _onSearchChanged(); // Re-filter if lists update
    }
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredCenters = widget.centers;
      } else {
        _filteredCenters = widget.centers
            .where((c) => c.name.toLowerCase().contains(query))
            .toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Define a list of smooth gradients or colors for variety
    final List<List<Color>> gradients = [
      [Colors.blueAccent, Colors.blue],
      [Colors.purpleAccent, Colors.purple],
      [Colors.orangeAccent, Colors.orange],
      [Colors.tealAccent, Colors.teal],
      [Colors.pinkAccent, Colors.pink],
      [Colors.indigoAccent, Colors.indigo],
    ];

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          const Text(
            'SELECT SERVICE CENTER',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 20),

          // Search Bar
          TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search...',
              hintStyle: TextStyle(color: Colors.grey.shade600),
              prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            ),
          ),
          const SizedBox(height: 24),

          // Flow / Wrap Layout
          Expanded(
            child: SingleChildScrollView(
              controller: widget.scrollController,
              child: _filteredCenters.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 48.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_off,
                              size: 48,
                              color: Colors.white.withOpacity(0.1),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No centers found',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                            if (_searchController.text.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              TextButton.icon(
                                onPressed: widget.onAdd,
                                icon: const Icon(Icons.add),
                                label: const Text("Create New"),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 12, // Horizontal gap
                        runSpacing: 12, // Vertical gap
                        alignment: WrapAlignment.start,
                        children: [
                          // Add New Button (Distinct Style)
                          InkWell(
                            onTap: widget.onAdd,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Theme.of(context).primaryColor,
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                color: Theme.of(
                                  context,
                                ).primaryColor.withOpacity(0.1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add,
                                    color: Theme.of(context).primaryColor,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "ADD NEW",
                                    style: TextStyle(
                                      color: Theme.of(context).primaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Center Items
                          ..._filteredCenters.map((center) {
                            final gradient =
                                gradients[(center.name.length) %
                                    gradients.length];
                            return InkWell(
                              onTap: () => widget.onSelect(center.name),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      gradient[0].withOpacity(0.8),
                                      gradient[1],
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: gradient[1].withOpacity(0.3),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  center.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subLabel;
  final Color color;
  final VoidCallback onTap;
  final bool isOutlined;
  final bool isFullWidth;

  const _ActionButton({
    required this.icon,
    required this.label,
    this.subLabel,
    required this.color,
    required this.onTap,
    this.isOutlined = false,
    this.isFullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: isFullWidth ? double.infinity : null,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: isOutlined ? null : color.withOpacity(0.15),
            border: Border.all(
              color: isOutlined
                  ? color.withOpacity(0.5)
                  : color.withOpacity(0.3),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 28),
              if (isFullWidth) ...[
                const SizedBox(height: 8),
              ] else ...[
                const SizedBox(height: 12),
              ],
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 1.0,
                ),
                textAlign: TextAlign.center,
              ),
              if (subLabel != null) ...[
                const SizedBox(height: 4),
                Text(
                  subLabel!,
                  style: TextStyle(
                    color: color.withOpacity(0.8),
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PrinterSelectionDialog extends StatefulWidget {
  final List<PrinterDevice> devices;
  final EntryModel? entry; // Nullable for Connect-Only mode

  const _PrinterSelectionDialog({Key? key, required this.devices, this.entry})
    : super(key: key);

  @override
  State<_PrinterSelectionDialog> createState() =>
      _PrinterSelectionDialogState();
}

class _PrinterSelectionDialogState extends State<_PrinterSelectionDialog> {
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
              builder: (ctx) => _PrintPreviewDialog(entry: widget.entry!),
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

class _PrintPreviewDialog extends StatefulWidget {
  final EntryModel entry;

  const _PrintPreviewDialog({required this.entry});

  @override
  State<_PrintPreviewDialog> createState() => _PrintPreviewDialogState();
}

class _PrintPreviewDialogState extends State<_PrintPreviewDialog> {
  final GlobalKey _previewKey = GlobalKey();
  bool _isPrinting = false;

  Future<Uint8List> _captureLabelAsImage() async {
    try {
      RenderRepaintBoundary boundary =
          _previewKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      // Use higher pixel ratio for better QR code quality
      ui.Image image = await boundary.toImage(pixelRatio: 5.0);
      ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return byteData!.buffer.asUint8List();
    } catch (e) {
      throw Exception("Error capturing image: $e");
    }
  }

  Future<void> _print(BuildContext context) async {
    setState(() => _isPrinting = true);
    try {
      final imageBytes = await _captureLabelAsImage();
      final service = PrintingService();
      await service.printImage(imageBytes);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Printed successfully')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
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
      title: const Text('Print Preview', style: TextStyle(color: Colors.white)),
      content: SingleChildScrollView(
        child: Column(
          children: [
            const Text(
              'Label Preview (5cm x 2.5cm)',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 16),
            // Preview
            Center(
              child: PrintLabelPreview(
                entry: widget.entry,
                previewKey: _previewKey,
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
        ElevatedButton.icon(
          onPressed: _isPrinting ? null : () => _print(context),
          icon: _isPrinting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.print),
          label: const Text('Print as Image'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
