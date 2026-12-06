import '../../domain/entities/address_entity.dart';

class AddressModel extends AddressEntity {
  const AddressModel({
    required super.id,
    required super.label,
    required super.recipientName,
    required super.phone,
    required super.governorate,
    required super.area,
    required super.street,
    required super.building,
    super.floor,
    super.apartment,
    super.landmark,
    super.latitude,
    super.longitude,
    super.isDefault,
  });

  factory AddressModel.fromEntity(AddressEntity entity) {
    return AddressModel(
      id: entity.id,
      label: entity.label,
      recipientName: entity.recipientName,
      phone: entity.phone,
      governorate: entity.governorate,
      area: entity.area,
      street: entity.street,
      building: entity.building,
      floor: entity.floor,
      apartment: entity.apartment,
      landmark: entity.landmark,
      latitude: entity.latitude,
      longitude: entity.longitude,
      isDefault: entity.isDefault,
    );
  }

  factory AddressModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return AddressModel(
      id: docId ?? (map['id'] as String? ?? ''),
      label: (map['label'] as String?) ?? 'Home',
      recipientName: (map['recipientName'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      governorate: (map['governorate'] as String?) ?? 'Cairo',
      area: (map['area'] as String?) ?? 'Nasr City',
      street: (map['street'] as String?) ?? '',
      building: (map['building'] as String?) ?? '',
      floor: (map['floor'] as String?) ?? '',
      apartment: (map['apartment'] as String?) ?? '',
      landmark: (map['landmark'] as String?) ?? '',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      isDefault: (map['isDefault'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'label': label,
      'recipientName': recipientName,
      'phone': phone,
      'governorate': governorate,
      'area': area,
      'street': street,
      'building': building,
      'floor': floor,
      'apartment': apartment,
      'landmark': landmark,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'isDefault': isDefault,
    };
  }
}
