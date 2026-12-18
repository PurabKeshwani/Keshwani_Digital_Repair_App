import 'package:flutter/material.dart';

class DeviceTypeOption {
  final String label;
  final IconData icon;

  const DeviceTypeOption({required this.label, required this.icon});
}

const List<DeviceTypeOption> kDeviceTypes = [
  DeviceTypeOption(label: 'Laptop', icon: Icons.laptop_mac),
  DeviceTypeOption(label: 'Printer', icon: Icons.print),
  DeviceTypeOption(label: 'Desktop', icon: Icons.desktop_windows),
  DeviceTypeOption(label: 'TV', icon: Icons.tv),
  DeviceTypeOption(label: 'CCTV', icon: Icons.camera_alt_outlined),
  DeviceTypeOption(label: 'Other', icon: Icons.devices_other),
];

/// Curated serializable icon registry (safe for Flutter release icon tree-shaking).
const Map<String, IconData> kDeviceIssueIcons = {
  'screen': Icons.broken_image_outlined,
  'battery': Icons.battery_alert,
  'charging': Icons.electrical_services,
  'software': Icons.system_security_update,
  'hinge': Icons.laptop_chromebook,
  'keyboard': Icons.keyboard,
  'water': Icons.water_drop,
  'power_off': Icons.power_off,
  'paper_jam': Icons.description_outlined,
  'cartridge': Icons.invert_colors,
  'print': Icons.print_disabled_outlined,
  'scanner': Icons.scanner,
  'display': Icons.monitor,
  'memory': Icons.memory,
  'storage': Icons.storage,
  'board': Icons.developer_board,
  'heat': Icons.thermostat,
  'light': Icons.light_mode_outlined,
  'sound': Icons.volume_off_outlined,
  'remote': Icons.settings_remote,
  'camera': Icons.videocam_off_outlined,
  'dvr': Icons.dvr,
  'cable': Icons.cable,
  'wifi': Icons.wifi_off,
  'build': Icons.build_outlined,
  'usb': Icons.usb,
  'speaker': Icons.speaker_outlined,
  'warning': Icons.warning_amber_rounded,
  'touch': Icons.touch_app_outlined,
  'speed': Icons.speed,
};

IconData resolveIssueIcon(String iconKey) {
  return kDeviceIssueIcons[iconKey] ?? Icons.build_outlined;
}

class DeviceIssueOption {
  final String id;
  final String deviceType;
  final String label;
  final String iconKey;
  final int sortOrder;

  const DeviceIssueOption({
    required this.id,
    required this.deviceType,
    required this.label,
    required this.iconKey,
    this.sortOrder = 0,
  });

  IconData get icon => resolveIssueIcon(iconKey);

  DeviceIssueOption copyWith({
    String? id,
    String? deviceType,
    String? label,
    String? iconKey,
    int? sortOrder,
  }) {
    return DeviceIssueOption(
      id: id ?? this.id,
      deviceType: deviceType ?? this.deviceType,
      label: label ?? this.label,
      iconKey: iconKey ?? this.iconKey,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'device_type': deviceType,
      'label': label,
      'icon_key': iconKey,
      'sort_order': sortOrder,
    };
  }

  Map<String, dynamic> toInsertMap() {
    return {
      'device_type': deviceType,
      'label': label,
      'icon_key': iconKey,
      'sort_order': sortOrder,
    };
  }

  factory DeviceIssueOption.fromMap(Map<String, dynamic> map) {
    return DeviceIssueOption(
      id: map['id']?.toString() ?? '',
      deviceType: map['device_type']?.toString() ?? 'Other',
      label: map['label']?.toString() ?? '',
      iconKey: map['icon_key']?.toString() ?? 'build',
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

const Map<String, List<({String label, String iconKey})>>
kDefaultDeviceIssueOptions = {
  'Laptop': [
    (label: 'Screen', iconKey: 'screen'),
    (label: 'Battery', iconKey: 'battery'),
    (label: 'Charging', iconKey: 'charging'),
    (label: 'Software', iconKey: 'software'),
    (label: 'Hinge', iconKey: 'hinge'),
    (label: 'Keyboard', iconKey: 'keyboard'),
    (label: 'Water', iconKey: 'water'),
    (label: 'Dead', iconKey: 'power_off'),
  ],
  'Printer': [
    (label: 'Paper Jam', iconKey: 'paper_jam'),
    (label: 'Cartridge', iconKey: 'cartridge'),
    (label: 'Print Quality', iconKey: 'print'),
    (label: 'Scanner', iconKey: 'scanner'),
    (label: 'Driver', iconKey: 'software'),
    (label: 'Power', iconKey: 'charging'),
    (label: 'Cable/USB', iconKey: 'usb'),
    (label: 'Dead', iconKey: 'power_off'),
  ],
  'Desktop': [
    (label: 'No Display', iconKey: 'display'),
    (label: 'SMPS/Power', iconKey: 'charging'),
    (label: 'RAM/Beep', iconKey: 'memory'),
    (label: 'Hard Disk', iconKey: 'storage'),
    (label: 'Motherboard', iconKey: 'board'),
    (label: 'Software', iconKey: 'software'),
    (label: 'Heating', iconKey: 'heat'),
    (label: 'Dead', iconKey: 'power_off'),
  ],
  'TV': [
    (label: 'Screen', iconKey: 'screen'),
    (label: 'Backlight', iconKey: 'light'),
    (label: 'Sound', iconKey: 'sound'),
    (label: 'Power', iconKey: 'charging'),
    (label: 'Remote/IR', iconKey: 'remote'),
    (label: 'Motherboard', iconKey: 'board'),
    (label: 'Software', iconKey: 'software'),
    (label: 'Dead', iconKey: 'power_off'),
  ],
  'CCTV': [
    (label: 'No Video', iconKey: 'camera'),
    (label: 'DVR/NVR', iconKey: 'dvr'),
    (label: 'Hard Disk', iconKey: 'storage'),
    (label: 'Power', iconKey: 'charging'),
    (label: 'Cable', iconKey: 'cable'),
    (label: 'Network', iconKey: 'wifi'),
    (label: 'Water', iconKey: 'water'),
    (label: 'Dead', iconKey: 'power_off'),
  ],
  'Other': [
    (label: 'Power', iconKey: 'charging'),
    (label: 'Physical', iconKey: 'warning'),
    (label: 'Software', iconKey: 'software'),
    (label: 'Water', iconKey: 'water'),
    (label: 'Cable', iconKey: 'cable'),
    (label: 'Sound', iconKey: 'sound'),
    (label: 'Display', iconKey: 'display'),
    (label: 'Dead', iconKey: 'power_off'),
  ],
};

List<DeviceIssueOption> defaultIssueOptionsFor(String deviceType) {
  final defaults =
      kDefaultDeviceIssueOptions[deviceType] ??
      kDefaultDeviceIssueOptions['Other']!;
  return List.generate(
    defaults.length,
    (index) => DeviceIssueOption(
      id: 'default_${deviceType.toLowerCase()}_$index',
      deviceType: deviceType,
      label: defaults[index].label,
      iconKey: defaults[index].iconKey,
      sortOrder: index,
    ),
  );
}
