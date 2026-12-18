import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/device_issue_option.dart';
import '../providers/device_options_provider.dart';

class EditOptionsScreen extends StatefulWidget {
  final String? initialDeviceType;

  const EditOptionsScreen({super.key, this.initialDeviceType});

  @override
  State<EditOptionsScreen> createState() => _EditOptionsScreenState();
}

class _EditOptionsScreenState extends State<EditOptionsScreen> {
  late String _selectedDeviceType;

  @override
  void initState() {
    super.initState();
    final isValidInitial =
        widget.initialDeviceType != null &&
        kDeviceTypes.any((d) => d.label == widget.initialDeviceType);
    _selectedDeviceType = isValidInitial
        ? widget.initialDeviceType!
        : kDeviceTypes.first.label;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DeviceOptionsProvider>().fetchOptions(silent: true);
    });
  }

  Future<void> _showOptionDialog({DeviceIssueOption? existing}) async {
    final isEditing = existing != null;
    final savedLabel = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _OptionEditorDialog(
        deviceType: _selectedDeviceType,
        existing: existing,
      ),
    );

    if (savedLabel != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing
                ? 'Updated "$savedLabel" for $_selectedDeviceType'
                : 'Added "$savedLabel" to $_selectedDeviceType',
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(DeviceIssueOption option) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text(
          'Delete Option?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove "${option.label}" from ${option.deviceType} issue options?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'DELETE',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final error = await context.read<DeviceOptionsProvider>().deleteOption(
      option,
    );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? 'Deleted "${option.label}" from ${option.deviceType}',
        ),
        backgroundColor: error != null ? Colors.red : Colors.grey.shade800,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmResetDefaults() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'Reset $_selectedDeviceType?',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Restore the default issue options for $_selectedDeviceType? Any custom options for this device type will be replaced.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'RESET',
              style: TextStyle(color: Theme.of(context).primaryColor),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final error = await context
        .read<DeviceOptionsProvider>()
        .resetDeviceTypeToDefaults(_selectedDeviceType);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? 'Restored defaults for $_selectedDeviceType',
        ),
        backgroundColor: error != null ? Colors.red : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryOrange = Theme.of(context).primaryColor;
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final provider = context.watch<DeviceOptionsProvider>();
    final options = provider.optionsFor(_selectedDeviceType);

    return Scaffold(
      appBar: AppBar(
        title: const Text('EDIT OPTIONS'),
        actions: [
          IconButton(
            onPressed: () => provider.fetchOptions(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Sync Options',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showOptionDialog(),
        icon: const Icon(Icons.add),
        label: const Text(
          'ADD OPTION',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (provider.syncError != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withOpacity(0.4)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    color: Colors.amber,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      provider.syncError!,
                      style: const TextStyle(color: Colors.amber, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

          // Device Type Selector
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'SELECT DEVICE TYPE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.white.withOpacity(0.5),
                letterSpacing: 1.8,
              ),
            ),
          ),
          SizedBox(
            height: 82,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: kDeviceTypes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final device = kDeviceTypes[index];
                final isSelected = device.label == _selectedDeviceType;
                final count = provider.optionsFor(device.label).length;
                return GestureDetector(
                  onTap: () =>
                      setState(() => _selectedDeviceType = device.label),
                  child: Container(
                    width: 84,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? primaryOrange.withOpacity(0.16)
                          : surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? primaryOrange
                            : Colors.white.withOpacity(0.06),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          device.icon,
                          size: 22,
                          color: isSelected
                              ? primaryOrange
                              : Colors.grey.shade400,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          device.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : Colors.grey.shade400,
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$count',
                          style: TextStyle(
                            color: isSelected
                                ? primaryOrange
                                : Colors.grey.shade600,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Section Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${_selectedDeviceType.toUpperCase()} ISSUE OPTIONS (${options.length})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white.withOpacity(0.5),
                      letterSpacing: 1.6,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _confirmResetDefaults,
                  icon: const Icon(Icons.restore, size: 16),
                  label: const Text('Reset'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey.shade400,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),

          if (provider.isLoading && options.isEmpty)
            const Expanded(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (options.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.list_alt_outlined,
                        size: 48,
                        color: Colors.grey.shade700,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No issue options for $_selectedDeviceType',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add options below or restore the defaults.',
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed: _confirmResetDefaults,
                        icon: const Icon(Icons.restore),
                        label: const Text('Restore Defaults'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryOrange,
                          side: BorderSide(color: primaryOrange),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                buildDefaultDragHandles: false,
                itemCount: options.length,
                onReorder: (oldIndex, newIndex) {
                  provider.reorderOptions(
                    _selectedDeviceType,
                    oldIndex,
                    newIndex,
                  );
                },
                itemBuilder: (context, index) {
                  final option = options[index];
                  return Container(
                    key: ValueKey(option.id),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      leading: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ReorderableDragStartListener(
                            index: index,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(
                                Icons.drag_indicator,
                                color: Colors.grey.shade600,
                                size: 20,
                              ),
                            ),
                          ),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: primaryOrange.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              option.icon,
                              color: primaryOrange,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      title: Text(
                        option.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () =>
                                _showOptionDialog(existing: option),
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: Colors.blueAccent,
                              size: 20,
                            ),
                            tooltip: 'Edit',
                          ),
                          IconButton(
                            onPressed: () => _confirmDelete(option),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            tooltip: 'Delete',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _OptionEditorDialog extends StatefulWidget {
  final String deviceType;
  final DeviceIssueOption? existing;

  const _OptionEditorDialog({required this.deviceType, this.existing});

  @override
  State<_OptionEditorDialog> createState() => _OptionEditorDialogState();
}

class _OptionEditorDialogState extends State<_OptionEditorDialog> {
  late final TextEditingController _controller;
  late String _selectedIconKey;
  String? _errorText;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.existing?.label ?? '');
    _selectedIconKey = widget.existing?.iconKey ?? 'build';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    final label = _controller.text.trim();
    if (label.isEmpty) {
      setState(() => _errorText = 'Please enter an option name');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final provider = context.read<DeviceOptionsProvider>();
    final String? resultError;
    if (widget.existing != null) {
      resultError = await provider.updateOption(
        existing: widget.existing!,
        newLabel: label,
        newIconKey: _selectedIconKey,
      );
    } else {
      resultError = await provider.addOption(
        deviceType: widget.deviceType,
        label: label,
        iconKey: _selectedIconKey,
      );
    }

    if (!mounted) return;

    if (resultError != null) {
      setState(() {
        _isSaving = false;
        _errorText = resultError;
      });
    } else {
      Navigator.of(context).pop(label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final primaryOrange = Theme.of(context).primaryColor;
    final iconEntries = kDeviceIssueIcons.entries.toList();

    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withOpacity(0.08)),
      ),
      title: Text(
        isEditing
            ? 'Edit ${widget.deviceType} Option'
            : 'Add ${widget.deviceType} Option',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(color: Colors.white),
                onSubmitted: (_) => _handleSave(),
                decoration: InputDecoration(
                  hintText: 'e.g. Screen, Paper Jam, No Display',
                  prefixIcon: Icon(
                    resolveIssueIcon(_selectedIconKey),
                    color: primaryOrange,
                  ),
                  fillColor: Colors.black38,
                  errorText: _errorText,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'ICON',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.white.withOpacity(0.5),
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: iconEntries.map((entry) {
                  final isSelected = entry.key == _selectedIconKey;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _selectedIconKey = entry.key),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? primaryOrange.withOpacity(0.2)
                            : Colors.black26,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? primaryOrange
                              : Colors.white.withOpacity(0.08),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Icon(
                        entry.value,
                        size: 20,
                        color: isSelected
                            ? primaryOrange
                            : Colors.grey.shade400,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Colors.white60),
          child: const Text('CANCEL'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _handleSave,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
              : Text(isEditing ? 'SAVE' : 'ADD'),
        ),
      ],
    );
  }
}
