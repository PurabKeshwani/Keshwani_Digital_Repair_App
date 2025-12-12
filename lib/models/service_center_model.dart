class ServiceCenterModel {
  final String id;
  final String name;

  ServiceCenterModel({required this.id, required this.name});

  factory ServiceCenterModel.fromMap(Map<String, dynamic> map) {
    return ServiceCenterModel(id: map['id'] ?? '', name: map['name'] ?? '');
  }

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name};
  }
}
