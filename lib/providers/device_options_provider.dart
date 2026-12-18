import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/device_issue_option.dart';

class DeviceOptionsProvider with ChangeNotifier {
  static const String _tableName = 'device_issue_options';

  final SupabaseClient _supabase = Supabase.instance.client;
  final Uuid _uuid = const Uuid();

  final Map<String, List<DeviceIssueOption>> _optionsByDevice = {
    for (final device in kDeviceTypes)
      device.label: defaultIssueOptionsFor(device.label),
  };

  final Set<String> _syncedDeviceTypes = {};
  RealtimeChannel? _realtimeChannel;
  StreamSubscription<AuthState>? _authSubscription;

  bool _isLoading = false;
  bool _isRemoteAvailable = true;
  String? _syncError;

  bool get isLoading => _isLoading;
  bool get isRemoteAvailable => _isRemoteAvailable;
  String? get syncError => _syncError;

  DeviceOptionsProvider() {
    _listenAuthChanges();
    if (_supabase.auth.currentSession != null) {
      fetchOptions();
      _subscribeRealtime();
    }
  }

  void _listenAuthChanges() {
    _authSubscription = _supabase.auth.onAuthStateChange.listen((data) {
      if (data.session != null) {
        fetchOptions();
        _subscribeRealtime();
      } else {
        _unsubscribeRealtime();
      }
    });
  }

  void _subscribeRealtime() {
    if (_realtimeChannel != null) return;
    try {
      _realtimeChannel = _supabase
          .channel('public:$_tableName')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tableName,
            callback: (_) {
              fetchOptions(silent: true);
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Error subscribing to $_tableName realtime: $e');
    }
  }

  void _unsubscribeRealtime() {
    final channel = _realtimeChannel;
    if (channel != null) {
      _supabase.removeChannel(channel);
      _realtimeChannel = null;
    }
  }

  List<DeviceIssueOption> optionsFor(String deviceType) {
    final list = _optionsByDevice[deviceType];
    if (list == null) return const [];
    return List.unmodifiable(list);
  }

  Future<void> fetchOptions({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final response = await _supabase
          .from(_tableName)
          .select()
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);

      final rows = (response as List<dynamic>)
          .map((json) => DeviceIssueOption.fromMap(json as Map<String, dynamic>))
          .toList();

      final grouped = <String, List<DeviceIssueOption>>{};
      for (final row in rows) {
        grouped.putIfAbsent(row.deviceType, () => []).add(row);
      }

      _syncedDeviceTypes
        ..clear()
        ..addAll(grouped.keys);

      for (final device in kDeviceTypes) {
        final label = device.label;
        if (grouped.containsKey(label)) {
          _optionsByDevice[label] = grouped[label]!;
        } else if (!_syncedDeviceTypes.contains(label)) {
          // Keep defaults until that device type has rows in Supabase.
          _optionsByDevice[label] = defaultIssueOptionsFor(label);
        }
      }

      _isRemoteAvailable = true;
      _syncError = null;
    } catch (e) {
      debugPrint('Error fetching device issue options: $e');
      _isRemoteAvailable = false;
      _syncError =
          'Cloud sync unavailable. Changes apply live on this device until '
          'supabase_schema_update_v4.sql is run in Supabase.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  bool _isLocalDefaultId(String id) =>
      id.startsWith('default_') || id.startsWith('local_');

  bool _hasDuplicateLabel(
    String deviceType,
    String label, {
    String? excludeId,
  }) {
    final normalized = label.trim().toLowerCase();
    return (_optionsByDevice[deviceType] ?? []).any(
      (o) => o.id != excludeId && o.label.trim().toLowerCase() == normalized,
    );
  }

  /// Ensures a device type's default options are persisted in Supabase before
  /// modifying a single item so the other default items aren't lost.
  Future<void> _ensureSeededRemotely(String deviceType) async {
    if (!_isRemoteAvailable) return;
    if (_syncedDeviceTypes.contains(deviceType)) return;

    final current = _optionsByDevice[deviceType] ?? [];
    if (current.isEmpty) {
      _syncedDeviceTypes.add(deviceType);
      return;
    }

    final payload = List.generate(
      current.length,
      (index) => current[index].copyWith(sortOrder: index).toInsertMap(),
    );

    final response = await _supabase.from(_tableName).insert(payload).select();
    final inserted = (response as List<dynamic>)
        .map((json) => DeviceIssueOption.fromMap(json as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    _optionsByDevice[deviceType] = inserted;
    _syncedDeviceTypes.add(deviceType);
  }

  Future<String?> addOption({
    required String deviceType,
    required String label,
    required String iconKey,
  }) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return 'Option name is required.';
    if (_hasDuplicateLabel(deviceType, trimmed)) {
      return '"$trimmed" already exists for $deviceType.';
    }

    final current = List<DeviceIssueOption>.from(
      _optionsByDevice[deviceType] ?? [],
    );
    final nextOrder = current.length;

    if (!_isRemoteAvailable) {
      current.add(
        DeviceIssueOption(
          id: 'local_${_uuid.v4()}',
          deviceType: deviceType,
          label: trimmed,
          iconKey: iconKey,
          sortOrder: nextOrder,
        ),
      );
      _optionsByDevice[deviceType] = current;
      notifyListeners();
      return null;
    }

    try {
      await _ensureSeededRemotely(deviceType);
      final latestList = List<DeviceIssueOption>.from(
        _optionsByDevice[deviceType] ?? [],
      );
      final response = await _supabase
          .from(_tableName)
          .insert({
            'device_type': deviceType,
            'label': trimmed,
            'icon_key': iconKey,
            'sort_order': latestList.length,
          })
          .select()
          .single();

      final newOption = DeviceIssueOption.fromMap(response);
      latestList.add(newOption);
      _optionsByDevice[deviceType] = latestList;
      _syncedDeviceTypes.add(deviceType);
      _syncError = null;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Error adding device issue option: $e');
      _isRemoteAvailable = false;
      _syncError =
          'Cloud sync unavailable. Added locally for this session — run '
          'supabase_schema_update_v4.sql in Supabase to persist & sync.';
      current.add(
        DeviceIssueOption(
          id: 'local_${_uuid.v4()}',
          deviceType: deviceType,
          label: trimmed,
          iconKey: iconKey,
          sortOrder: nextOrder,
        ),
      );
      _optionsByDevice[deviceType] = current;
      notifyListeners();
      return null;
    }
  }

  Future<String?> updateOption({
    required DeviceIssueOption existing,
    required String newLabel,
    required String newIconKey,
  }) async {
    final trimmed = newLabel.trim();
    if (trimmed.isEmpty) return 'Option name is required.';
    if (_hasDuplicateLabel(existing.deviceType, trimmed, excludeId: existing.id)) {
      return '"$trimmed" already exists for ${existing.deviceType}.';
    }

    final deviceType = existing.deviceType;
    final previousList = List<DeviceIssueOption>.from(
      _optionsByDevice[deviceType] ?? [],
    );

    if (!_isRemoteAvailable) {
      final index = previousList.indexWhere((o) => o.id == existing.id);
      if (index != -1) {
        previousList[index] = existing.copyWith(
          label: trimmed,
          iconKey: newIconKey,
        );
        _optionsByDevice[deviceType] = previousList;
        notifyListeners();
      }
      return null;
    }

    try {
      String targetId = existing.id;
      if (_isLocalDefaultId(existing.id)) {
        await _ensureSeededRemotely(deviceType);
        final seeded = _optionsByDevice[deviceType] ?? [];
        final match = seeded.firstWhere(
          (o) => o.label.toLowerCase() == existing.label.toLowerCase(),
          orElse: () => existing,
        );
        targetId = match.id;
      }

      final updatedList = List<DeviceIssueOption>.from(
        _optionsByDevice[deviceType] ?? [],
      );
      final idx = updatedList.indexWhere((o) => o.id == targetId);
      if (idx == -1) return 'Option not found.';

      updatedList[idx] = updatedList[idx].copyWith(
        label: trimmed,
        iconKey: newIconKey,
      );
      _optionsByDevice[deviceType] = updatedList;
      notifyListeners();

      await _supabase
          .from(_tableName)
          .update({
            'label': trimmed,
            'icon_key': newIconKey,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', targetId);

      _syncError = null;
      return null;
    } catch (e) {
      debugPrint('Error updating device issue option: $e');
      _optionsByDevice[deviceType] = previousList;
      notifyListeners();
      return 'Failed to update option: $e';
    }
  }

  Future<String?> deleteOption(DeviceIssueOption option) async {
    final deviceType = option.deviceType;
    final previousList = List<DeviceIssueOption>.from(
      _optionsByDevice[deviceType] ?? [],
    );

    if (!_isRemoteAvailable) {
      previousList.removeWhere((o) => o.id == option.id);
      _optionsByDevice[deviceType] = _renumber(previousList);
      notifyListeners();
      return null;
    }

    try {
      String targetId = option.id;
      if (_isLocalDefaultId(option.id)) {
        await _ensureSeededRemotely(deviceType);
        final seeded = _optionsByDevice[deviceType] ?? [];
        final match = seeded.firstWhere(
          (o) => o.label.toLowerCase() == option.label.toLowerCase(),
          orElse: () => option,
        );
        targetId = match.id;
      }

      final updatedList = List<DeviceIssueOption>.from(
        _optionsByDevice[deviceType] ?? [],
      )..removeWhere((o) => o.id == targetId);
      _optionsByDevice[deviceType] = _renumber(updatedList);
      notifyListeners();

      await _supabase.from(_tableName).delete().eq('id', targetId);
      _syncError = null;
      return null;
    } catch (e) {
      debugPrint('Error deleting device issue option: $e');
      _optionsByDevice[deviceType] = previousList;
      notifyListeners();
      return 'Failed to delete option: $e';
    }
  }

  Future<void> reorderOptions(
    String deviceType,
    int oldIndex,
    int newIndex,
  ) async {
    final current = List<DeviceIssueOption>.from(
      _optionsByDevice[deviceType] ?? [],
    );
    if (oldIndex < 0 || oldIndex >= current.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= current.length) return;

    final moved = current.removeAt(oldIndex);
    current.insert(newIndex, moved);
    final reordered = _renumber(current);

    _optionsByDevice[deviceType] = reordered;
    notifyListeners();

    if (!_isRemoteAvailable) return;

    try {
      final needsSeed = reordered.any((o) => _isLocalDefaultId(o.id));
      if (needsSeed) {
        final payload = reordered.map((o) => o.toInsertMap()).toList();
        final response = await _supabase
            .from(_tableName)
            .insert(payload)
            .select();
        final inserted = (response as List<dynamic>)
            .map(
              (json) => DeviceIssueOption.fromMap(json as Map<String, dynamic>),
            )
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        _optionsByDevice[deviceType] = inserted;
        _syncedDeviceTypes.add(deviceType);
        notifyListeners();
        return;
      }

      for (final option in reordered) {
        await _supabase
            .from(_tableName)
            .update({
              'sort_order': option.sortOrder,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', option.id);
      }
      _syncError = null;
    } catch (e) {
      debugPrint('Error reordering device issue options: $e');
    }
  }

  Future<String?> resetDeviceTypeToDefaults(String deviceType) async {
    final previousList = List<DeviceIssueOption>.from(
      _optionsByDevice[deviceType] ?? [],
    );
    final defaults = defaultIssueOptionsFor(deviceType);

    if (!_isRemoteAvailable) {
      _optionsByDevice[deviceType] = defaults;
      notifyListeners();
      return null;
    }

    try {
      await _supabase.from(_tableName).delete().eq('device_type', deviceType);
      final payload = defaults.map((o) => o.toInsertMap()).toList();
      final response = await _supabase.from(_tableName).insert(payload).select();
      final inserted = (response as List<dynamic>)
          .map(
            (json) => DeviceIssueOption.fromMap(json as Map<String, dynamic>),
          )
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      _optionsByDevice[deviceType] = inserted;
      _syncedDeviceTypes.add(deviceType);
      _syncError = null;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Error resetting device issue options: $e');
      _optionsByDevice[deviceType] = previousList;
      notifyListeners();
      return 'Failed to reset options: $e';
    }
  }

  List<DeviceIssueOption> _renumber(List<DeviceIssueOption> items) {
    return List.generate(
      items.length,
      (index) => items[index].copyWith(sortOrder: index),
    );
  }

  @override
  void dispose() {
    _unsubscribeRealtime();
    _authSubscription?.cancel();
    super.dispose();
  }
}
