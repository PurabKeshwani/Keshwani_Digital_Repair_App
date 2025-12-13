import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/entry_model.dart';
import '../models/service_center_model.dart';

class EntryProvider with ChangeNotifier {
  final _supabase = Supabase.instance.client;
  List<EntryModel> _entries = [];
  bool _isLoading = false;

  List<EntryModel> get pendingEntries =>
      _entries.where((e) => !e.isCompleted).toList();

  List<EntryModel> get completedEntries =>
      _entries.where((e) => e.isCompleted).toList();

  List<EntryModel> get allEntries => List.unmodifiable(_entries);

  bool get isLoading => _isLoading;

  EntryProvider() {
    fetchEntries();
    fetchServiceCenters();
  }

  Future<void> fetchEntries() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _supabase
          .from('entries')
          .select()
          .order('created_at', ascending: false);

      final data = response as List<dynamic>;
      _entries = data.map((json) => EntryModel.fromMap(json)).toList();
    } catch (e) {
      debugPrint('Error fetching entries: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addEntry(EntryModel entry) async {
    try {
      // Create map but remove 'id' to let Supabase generate it
      // OR generate uuid locally if we want optimistic UI.
      // Let's rely on Supabase return data for ID or simple optimistic.
      // Actually, EntryModel takes ID. Let's assume we pass a temp ID or generate one.
      // Ideally we insert and get back the row.

      final entryMap = entry.toMap();
      entryMap.remove('id'); // Remove ID so DB generates it

      final response = await _supabase
          .from('entries')
          .insert(entryMap)
          .select()
          .single();

      final newEntry = EntryModel.fromMap(response);
      _entries.insert(0, newEntry);
      notifyListeners();
    } catch (e) {
      debugPrint('Error adding entry: $e');
      // Ideally show error
    }
  }

  Future<void> updateEntry(EntryModel entry) async {
    final index = _entries.indexWhere((e) => e.id == entry.id);
    if (index != -1) {
      final oldEntry = _entries[index];
      _entries[index] = entry;
      notifyListeners();

      try {
        await _supabase
            .from('entries')
            .update(entry.toMap())
            .eq('id', entry.id);
      } catch (e) {
        debugPrint('Error updating entry: $e');
        _entries[index] = oldEntry;
        notifyListeners();
        rethrow;
      }
    }
  }

  Future<void> markAsCompleted(String id) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index != -1) {
      // Optimistic Update
      final oldEntry = _entries[index];
      _entries[index] = oldEntry.copyWith(isCompleted: true);
      notifyListeners();

      try {
        await _supabase
            .from('entries')
            .update({'is_completed': true})
            .eq('id', id);
      } catch (e) {
        // Revert on failure
        _entries[index] = oldEntry;
        notifyListeners();
        debugPrint('Error updating entry: $e');
      }
    }
  }

  Future<void> markAsPending(String id) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index != -1) {
      // Optimistic Update
      final oldEntry = _entries[index];
      _entries[index] = oldEntry.copyWith(isCompleted: false);
      notifyListeners();

      try {
        await _supabase
            .from('entries')
            .update({'is_completed': false})
            .eq('id', id);
      } catch (e) {
        // Revert on failure
        _entries[index] = oldEntry;
        notifyListeners();
        debugPrint('Error updating entry: $e');
      }
    }
  }

  Future<void> sendToWarranty(
    String id,
    String centerName,
    String serialNumber,
  ) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return;

    final oldEntry = _entries[index];
    final updatedEntry = oldEntry.copyWith(
      repairStage: 'at_center',
      centerName: centerName,
      sentDate: DateTime.now(),
      serialNumber: serialNumber,
    );

    _entries[index] = updatedEntry;
    notifyListeners();

    try {
      await _supabase
          .from('entries')
          .update({
            'repair_stage': 'at_center',
            'center_name': centerName,
            'sent_date': DateTime.now().toIso8601String(),
            'serial_number': serialNumber,
          })
          .eq('id', id);
    } catch (e) {
      debugPrint('Error sending/warranty: $e');
      _entries[index] = oldEntry;
      notifyListeners();
    }
  }

  Future<void> receiveFromWarranty(String id, String outcome) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return;

    final oldEntry = _entries[index];
    final updatedEntry = oldEntry.copyWith(
      repairStage: 'received_back',
      warrantyOutcome: outcome,
      receivedDate: DateTime.now(),
    );

    _entries[index] = updatedEntry;
    notifyListeners();

    try {
      await _supabase
          .from('entries')
          .update({
            'repair_stage': 'received_back',
            'warranty_outcome': outcome,
            'received_date': DateTime.now().toIso8601String(),
          })
          .eq('id', id);
    } catch (e) {
      debugPrint('Error receiving/warranty: $e');
      _entries[index] = oldEntry;
      notifyListeners();
    }
  }

  Future<void> deleteEntry(String id) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return;

    final deletedEntry = _entries[index];
    _entries.removeAt(index);
    notifyListeners();

    try {
      await _supabase.from('entries').delete().eq('id', id);
    } catch (e) {
      debugPrint('Error deleting entry: $e');
      // Revert if server fails
      _entries.insert(index, deletedEntry);
      notifyListeners();
      rethrow;
    }
  }

  List<ServiceCenterModel> _serviceCenters = [];
  List<ServiceCenterModel> get serviceCenters =>
      List.unmodifiable(_serviceCenters);

  Future<void> fetchServiceCenters() async {
    try {
      final response = await _supabase
          .from('service_centers')
          .select()
          .order('name', ascending: true);
      final data = response as List<dynamic>;
      _serviceCenters = data
          .map((json) => ServiceCenterModel.fromMap(json))
          .toList();
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching service centers: $e');
    }
  }

  Future<void> addServiceCenter(String name) async {
    try {
      final response = await _supabase
          .from('service_centers')
          .insert({'name': name})
          .select()
          .single();
      final newCenter = ServiceCenterModel.fromMap(response);
      _serviceCenters.add(newCenter);
      _serviceCenters.sort((a, b) => a.name.compareTo(b.name));
      notifyListeners();
    } catch (e) {
      debugPrint('Error adding service center: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    super.dispose();
  }
}
