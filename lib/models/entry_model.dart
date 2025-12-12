class EntryModel {
  final String id;
  final String customerName;
  final String customerMobile;
  final String deviceType; // Laptop, Printer, Desktop, TV, Other
  final String? customDeviceName; // Only if deviceType is 'Other'
  final bool isCompleted;
  final String? accessories; // Comma separated list or description
  final String addedBy; // User who created the entry
  final DateTime timestamp;
  final String? issue;
  final double? estimatedPrice;
  final String repairStage; // 'in_shop', 'at_center', 'received_back'
  final String? centerName;
  final String? warrantyOutcome; // 'replaced', 'repaired', 'rejected'
  final DateTime? sentDate;
  final DateTime? receivedDate;
  final bool isWarranty;
  final String? serialNumber;

  EntryModel({
    required this.id,
    required this.customerName,
    required this.customerMobile,
    required this.deviceType,
    this.customDeviceName,
    this.isCompleted = false,
    this.accessories,
    required this.addedBy,
    required this.timestamp,
    this.issue,
    this.estimatedPrice,
    this.repairStage = 'in_shop',
    this.centerName,
    this.warrantyOutcome,
    this.sentDate,
    this.receivedDate,
    this.isWarranty = false,
    this.serialNumber,
  });

  // CopyWith for state updates
  EntryModel copyWith({
    String? id,
    String? customerName,
    String? customerMobile,
    String? deviceType,
    String? customDeviceName,
    bool? isCompleted,
    String? accessories,
    String? addedBy,
    DateTime? timestamp,
    String? issue,
    double? estimatedPrice,
    String? repairStage,
    String? centerName,
    String? warrantyOutcome,
    DateTime? sentDate,
    DateTime? receivedDate,
    bool? isWarranty,
    String? serialNumber,
  }) {
    return EntryModel(
      id: id ?? this.id,
      customerName: customerName ?? this.customerName,
      customerMobile: customerMobile ?? this.customerMobile,
      deviceType: deviceType ?? this.deviceType,
      customDeviceName: customDeviceName ?? this.customDeviceName,
      isCompleted: isCompleted ?? this.isCompleted,
      accessories: accessories ?? this.accessories,
      addedBy: addedBy ?? this.addedBy,
      timestamp: timestamp ?? this.timestamp,
      issue: issue ?? this.issue,
      estimatedPrice: estimatedPrice ?? this.estimatedPrice,
      repairStage: repairStage ?? this.repairStage,
      centerName: centerName ?? this.centerName,
      warrantyOutcome: warrantyOutcome ?? this.warrantyOutcome,
      sentDate: sentDate ?? this.sentDate,
      receivedDate: receivedDate ?? this.receivedDate,
      isWarranty: isWarranty ?? this.isWarranty,
      serialNumber: serialNumber ?? this.serialNumber,
    );
  }

  // To Map (for future Supabase integration)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customer_name': customerName,
      'customer_mobile': customerMobile,
      'device_type': deviceType,
      'custom_device_name': customDeviceName,
      'is_completed': isCompleted,
      'accessories': accessories,
      'added_by': addedBy,
      'created_at': timestamp.toIso8601String(),
      'issue': issue,
      'estimated_price': estimatedPrice,
      'repair_stage': repairStage,
      'center_name': centerName,
      'warranty_outcome': warrantyOutcome,
      'sent_date': sentDate?.toIso8601String(),
      'received_date': receivedDate?.toIso8601String(),
      'is_warranty': isWarranty,
      'serial_number': serialNumber,
    };
  }

  // From Map (for future Supabase integration)
  factory EntryModel.fromMap(Map<String, dynamic> map) {
    return EntryModel(
      id: map['id'] ?? '',
      customerName: map['customer_name'] ?? '',
      customerMobile: map['customer_mobile'] ?? '',
      deviceType: map['device_type'] ?? '',
      customDeviceName: map['custom_device_name'],
      isCompleted: map['is_completed'] ?? false,
      accessories: map['accessories'],
      addedBy: map['added_by'] ?? 'Unknown',
      timestamp: DateTime.parse(map['created_at']),
      issue: map['issue'],
      estimatedPrice: map['estimated_price'] != null
          ? (map['estimated_price'] as num).toDouble()
          : null,
      repairStage: map['repair_stage'] ?? 'in_shop',
      centerName: map['center_name'],
      warrantyOutcome: map['warranty_outcome'],
      sentDate: map['sent_date'] != null
          ? DateTime.parse(map['sent_date'])
          : null,
      receivedDate: map['received_date'] != null
          ? DateTime.parse(map['received_date'])
          : null,
      isWarranty: map['is_warranty'] ?? false,
      serialNumber: map['serial_number'],
    );
  }
}
