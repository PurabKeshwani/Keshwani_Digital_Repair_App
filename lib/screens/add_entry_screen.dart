import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/entry_model.dart';
import '../models/device_issue_option.dart';
import '../providers/entry_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/device_options_provider.dart';
import 'edit_options_screen.dart';

class AddEntryScreen extends StatefulWidget {
  final EntryModel? entry;
  const AddEntryScreen({super.key, this.entry});

  @override
  State<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends State<AddEntryScreen> {
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    if (widget.entry != null) {
      _nameController.text = widget.entry!.customerName;
      _mobileController.text = widget.entry!.customerMobile;
      _selectedDeviceType = widget.entry!.deviceType;
      if (_selectedDeviceType == 'Other') {
        _customDeviceController.text = widget.entry!.customDeviceName ?? '';
      }
      _priceController.text =
          widget.entry!.estimatedPrice?.toInt().toString() ?? '';
      _isWarranty = widget.entry!.isWarranty;

      // Parse Accessories
      if (widget.entry!.accessories != null) {
        final parts = widget.entry!.accessories!.split(', ');
        if (parts.contains('Charger')) {
          _chargerIncluded = true;
          parts.remove('Charger');
        }
        _otherAccessoriesController.text = parts.join(', ');
      }

      // Parse Issue (Assume simple for now, or just set text)
      _issueController.text = widget.entry!.issue ?? '';
      // Ideally parse chips from text if possible, but text source of truth
      // Ideally parse chips from text if possible, but text source of truth
    } else {
      _mobileController.addListener(_onMobileChanged);
    }
    _nameController.addListener(_onNameChanged);
  }

  void _onMobileChanged() {
    if (_mobileController.text.length == 10) {
      final provider = Provider.of<EntryProvider>(context, listen: false);
      final existingEntry = provider.allEntries.firstWhere(
        (e) => e.customerMobile.contains(_mobileController.text),
        orElse: () => EntryModel(
          id: '',
          customerName: '',
          customerMobile: '',
          deviceType: '',
          addedBy: '',
          timestamp: DateTime.now(),
        ),
      );

      if (existingEntry.customerName.isNotEmpty) {
        setState(() {
          _nameController.text = existingEntry.customerName;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Welcome back, ${existingEntry.customerName}!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _customDeviceController = TextEditingController();
  final _otherAccessoriesController = TextEditingController();
  final _issueController = TextEditingController();
  final _priceController = TextEditingController();

  final _mobileFocusNode = FocusNode();

  String? _selectedDeviceType;

  final List<String> _selectedIssues = [];
  final List<String> _commonPrices = [
    '50',
    '100',
    '200',
    '500',
    '1000',
    '2000',
  ];

  bool _chargerIncluded = false;
  bool _isWarranty = false;

  // Contacts Logic
  List<Contact>? _contacts;
  List<Contact> _filteredContacts = [];
  bool _isLoadingContacts = false;

  Future<void> _fetchContacts() async {
    setState(() => _isLoadingContacts = true);
    if (await FlutterContacts.requestPermission()) {
      final contacts = await FlutterContacts.getContacts(
        withProperties: true,
        withPhoto: false,
      );
      setState(() {
        _contacts = contacts;
        _isLoadingContacts = false;
      });
      _filterContacts(_nameController.text);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contacts loaded! Start typing to search.'),
        ),
      );
    } else {
      setState(() => _isLoadingContacts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permission denied. Cannot access contacts.'),
        ),
      );
    }
  }

  void _filterContacts(String query) {
    if (_contacts == null) return;
    if (query.isEmpty) {
      setState(() => _filteredContacts = []);
      return;
    }
    final lowerQuery = query.toLowerCase();
    setState(() {
      _filteredContacts = _contacts!
          .where((c) {
            final nameMatch = c.displayName.toLowerCase().contains(lowerQuery);
            // Also check if any phone number roughly matches? User said "search in full name".
            // But handy to search by number too? "search in full name -> results...".
            // Stick to name as requested, but maybe simple number check too.
            return nameMatch;
          })
          .take(5)
          .toList(); // Limit results
    });
  }

  void _onNameChanged() {
    _filterContacts(_nameController.text);
  }

  void _updateIssueText() {
    // Optional: Auto-fill text field from chips.
    // Or just keep them separate. Let's append chips to text if empty?
    // Actually, user might want custom text. Let's just use chips as tags.
    // Simplifying: If text is empty, fill with chips.
    if (_issueController.text.isEmpty) {
      _issueController.text = _selectedIssues.join(', ');
    } else {
      // More complex logic to sync? Let's just append new selection?
      // Simple UX: Chips act as quick toggles. When submitting, we combine text + chips?
      // Or: Tapping chip appends to text field.
      final text = _selectedIssues.join(', ');
      _issueController.text = text;
    }
  }

  void _submitForm() {
    if (_selectedDeviceType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a device type'),
          backgroundColor: Colors.red.shade800,
        ),
      );
      return;
    }

    if (_formKey.currentState!.validate()) {
      final provider = Provider.of<EntryProvider>(context, listen: false);

      // Construct accessories string
      List<String> items = [];
      if (_chargerIncluded) items.add('Charger');
      if (_otherAccessoriesController.text.isNotEmpty) {
        items.add(_otherAccessoriesController.text);
      }
      String? accessoriesString = items.isNotEmpty ? items.join(', ') : null;

      if (widget.entry == null) {
        final newEntry = EntryModel(
          id: const Uuid().v4(),
          customerName: _nameController.text,
          customerMobile: _mobileController.text,
          deviceType: _selectedDeviceType!,
          customDeviceName: _selectedDeviceType == 'Other'
              ? _customDeviceController.text
              : null,
          accessories: accessoriesString,
          issue: _issueController.text,
          estimatedPrice: double.tryParse(_priceController.text),
          addedBy: Provider.of<AuthProvider>(context, listen: false).userName,
          timestamp: DateTime.now(),
          isWarranty: _isWarranty,
        );

        provider.addEntry(newEntry);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${newEntry.customerName} added successfully'),
            backgroundColor: Theme.of(context).primaryColor,
          ),
        );
      } else {
        // Update Logic
        final updatedEntry = widget.entry!.copyWith(
          customerName: _nameController.text,
          customerMobile: _mobileController.text,
          deviceType: _selectedDeviceType!,
          customDeviceName: _selectedDeviceType == 'Other'
              ? _customDeviceController.text
              : null,
          accessories: accessoriesString,
          issue: _issueController.text,
          estimatedPrice: double.tryParse(_priceController.text),
          isWarranty: _isWarranty,
        );

        provider.updateEntry(updatedEntry);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${updatedEntry.customerName} updated'),
            backgroundColor: Colors.green,
          ),
        );
      }
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _customDeviceController.dispose();
    _otherAccessoriesController.dispose();
    _issueController.dispose();
    _priceController.dispose();
    _mobileFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Theme references
    final primaryOrange = Theme.of(context).primaryColor;
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final optionsProvider = context.watch<DeviceOptionsProvider>();
    final issueOptions = _selectedDeviceType != null
        ? optionsProvider.optionsFor(_selectedDeviceType!)
        : const <DeviceIssueOption>[];
    final availableIssueLabels = issueOptions.map((o) => o.label).toSet();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry == null ? 'NEW ENTRY' : 'EDIT ENTRY'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CUSTOMER INFO',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withOpacity(0.5),
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Full Name Field (Moved Up)
                    TextFormField(
                      controller: _nameController,
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).requestFocus(_mobileFocusNode),
                      decoration: InputDecoration(
                        hintText: 'Full Name',
                        prefixIcon: const Icon(Icons.person_outline),
                        suffixIcon: IconButton(
                          icon: _isLoadingContacts
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  Icons.contacts,
                                  color: _contacts != null
                                      ? primaryOrange
                                      : Colors.grey,
                                ),
                          onPressed: _fetchContacts,
                          tooltip: 'Load Contacts',
                        ),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (value) =>
                          value!.isEmpty ? 'Name required' : null,
                    ),
                    const SizedBox(height: 16),

                    // Mobile Field (Moved Down)

                    // CONTACTS LIST
                    // CONTACTS LIST
                    if (_filteredContacts.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        constraints: const BoxConstraints(maxHeight: 250),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: ListView.separated(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            itemCount: _filteredContacts.length,
                            separatorBuilder: (ctx, i) => Divider(
                              height: 1,
                              color: Colors.white.withOpacity(0.05),
                            ),
                            itemBuilder: (context, index) {
                              final contact = _filteredContacts[index];
                              final phone = (contact.phones.isNotEmpty)
                                  ? contact.phones.first.number
                                  : 'No matches';
                              final initials = contact.displayName.isNotEmpty
                                  ? contact.displayName
                                        .trim()
                                        .split(' ')
                                        .map((e) => e.isNotEmpty ? e[0] : '')
                                        .take(2)
                                        .join()
                                        .toUpperCase()
                                  : '?';

                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    _nameController.text = contact.displayName;
                                    if (contact.phones.isNotEmpty) {
                                      String rawPhone =
                                          contact.phones.first.number;
                                      String cleanPhone = rawPhone.replaceAll(
                                        RegExp(r'[^\d+]'),
                                        '',
                                      );
                                      _mobileController.text = cleanPhone;
                                    }
                                    setState(() => _filteredContacts = []);
                                    FocusScope.of(context).unfocus();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 20,
                                          backgroundColor: primaryOrange
                                              .withOpacity(0.2),
                                          child: Text(
                                            initials,
                                            style: TextStyle(
                                              color: primaryOrange,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                contact.displayName,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.phone_iphone,
                                                    size: 12,
                                                    color: Colors.grey.shade500,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    phone,
                                                    style: TextStyle(
                                                      color:
                                                          Colors.grey.shade400,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.add_circle_outline,
                                          color: primaryOrange.withOpacity(0.5),
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                    const SizedBox(height: 16),

                    // Mobile Field
                    TextFormField(
                      controller: _mobileController,
                      focusNode: _mobileFocusNode,
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        hintText: 'Mobile Number',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty)
                          return 'Number required';
                        if (value.length < 10) return 'Invalid number';
                        return null;
                      },
                    ),
                    const SizedBox(height: 32),

                    Text(
                      'DEVICE TYPE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withOpacity(0.5),
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Visual Grid Selector
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.start,
                      children: kDeviceTypes.map((option) {
                        final isSelected = _selectedDeviceType == option.label;
                        return GestureDetector(
                          onTap: () {
                            if (_selectedDeviceType == option.label) return;
                            final nextLabels = optionsProvider
                                .optionsFor(option.label)
                                .map((o) => o.label)
                                .toSet();
                            setState(() {
                              _selectedDeviceType = option.label;
                              _selectedIssues.removeWhere(
                                (issue) => !nextLabels.contains(issue),
                              );
                            });
                          },
                          child: Container(
                            width:
                                (MediaQuery.of(context).size.width - 48 - 24) /
                                3, // 3 columns approx
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? primaryOrange.withOpacity(0.15)
                                  : surfaceColor,
                              border: Border.all(
                                color: isSelected
                                    ? primaryOrange
                                    : Colors.transparent,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: primaryOrange.withOpacity(0.3),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : [],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  option.icon,
                                  color: isSelected
                                      ? primaryOrange
                                      : Colors.grey.shade400,
                                  size: 28,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  option.label,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.grey.shade400,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    fontSize: 11,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    if (_selectedDeviceType == 'Other') ...[
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _customDeviceController,
                        style: const TextStyle(color: Colors.white),
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          hintText: 'Specify Device Name',
                          prefixIcon: Icon(Icons.edit_note),
                        ),
                        validator: (value) {
                          if (_selectedDeviceType == 'Other' &&
                              (value == null || value.isEmpty)) {
                            return 'Please specify';
                          }
                          return null;
                        },
                      ),
                    ],

                    const SizedBox(height: 32),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _selectedDeviceType != null
                                ? 'DEVICE ISSUE (${_selectedDeviceType!.toUpperCase()})'
                                : 'DEVICE ISSUE',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white.withOpacity(0.5),
                              letterSpacing: 2.0,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => EditOptionsScreen(
                                  initialDeviceType: _selectedDeviceType,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.tune, size: 14),
                          label: const Text(
                            'Edit',
                            style: TextStyle(fontSize: 12),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: primaryOrange,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_selectedDeviceType == null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 14,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.06),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.touch_app_outlined,
                              color: Colors.grey.shade500,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Select a device type above to show its issue options.',
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (issueOptions.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 14,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.06),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Colors.grey.shade500,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'No quick options for $_selectedDeviceType yet.',
                                style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => EditOptionsScreen(
                                      initialDeviceType: _selectedDeviceType,
                                    ),
                                  ),
                                );
                              },
                              child: const Text('Add'),
                            ),
                          ],
                        ),
                      )
                    else
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.start,
                        children: issueOptions.map((option) {
                          final label = option.label;
                          final isSelected = _selectedIssues.contains(label);
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedIssues.removeWhere(
                                  (issue) =>
                                      !availableIssueLabels.contains(issue),
                                );
                                if (isSelected) {
                                  _selectedIssues.remove(label);
                                } else {
                                  _selectedIssues.add(label);
                                }
                                _updateIssueText();
                              });
                            },
                            child: Container(
                              width:
                                  (MediaQuery.of(context).size.width -
                                      48 -
                                      36) /
                                  4, // 4 columns
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? primaryOrange.withOpacity(0.15)
                                    : surfaceColor,
                                border: Border.all(
                                  color: isSelected
                                      ? primaryOrange
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    option.icon,
                                    color: isSelected
                                        ? primaryOrange
                                        : Colors.grey.shade400,
                                    size: 24,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    label,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.grey.shade400,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 10,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _issueController,
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.next,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Describe issue (e.g. Broken Screen)',
                        prefixIcon: Icon(Icons.build_outlined),
                      ),
                      validator: (value) => (value == null || value.isEmpty)
                          ? 'Issue required'
                          : null,
                    ),

                    const SizedBox(height: 32),
                    Text(
                      'ESTIMATED PRICE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withOpacity(0.5),
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _priceController,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24, // Bigger font for Option C feel
                            fontWeight: FontWeight.bold,
                          ),
                          textInputAction: TextInputAction.next,
                          keyboardType: TextInputType.number,
                          textAlign:
                              TextAlign.center, // Center aligned for prominence
                          decoration: InputDecoration(
                            hintText: '0',
                            prefixIcon: const Icon(Icons.currency_rupee),
                            suffixIcon: IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white54,
                              ),
                              onPressed: () => _priceController.clear(),
                            ),
                            filled: true,
                            fillColor: surfaceColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 16,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _commonPrices.map((price) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: ActionChip(
                                  label: Text('+ ₹$price'),
                                  backgroundColor: surfaceColor,
                                  labelStyle: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  side: BorderSide(
                                    color: Colors.white.withOpacity(0.1),
                                    width: 1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  onPressed: () {
                                    int current =
                                        int.tryParse(_priceController.text) ??
                                        0;
                                    int add = int.parse(price);
                                    _priceController.text = (current + add)
                                        .toString();
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),
                    Text(
                      'ACCESSORIES',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withOpacity(0.5),
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Charger Toggle
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Charger Included',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        'Did the customer provide a charger?',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      activeColor: primaryOrange,
                      value: _chargerIncluded,
                      onChanged: (val) =>
                          setState(() => _chargerIncluded = val),
                    ),

                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Under Warranty',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        'Is this device still under warranty?',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      activeColor: Colors.deepPurpleAccent,
                      value: _isWarranty,
                      onChanged: (val) => setState(() => _isWarranty = val),
                    ),

                    const SizedBox(height: 8),

                    // Other Accessories
                    TextFormField(
                      controller: _otherAccessoriesController,
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submitForm(),
                      decoration: const InputDecoration(
                        hintText: 'Other (Bag, Cable, Mouse...)',
                        prefixIcon: Icon(Icons.shopping_bag_outlined),
                      ),
                    ),

                    const SizedBox(height: 48),

                    // Add Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _submitForm,
                        child: Text(
                          widget.entry == null
                              ? 'CREATE ENTRY'
                              : 'UPDATE ENTRY',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
