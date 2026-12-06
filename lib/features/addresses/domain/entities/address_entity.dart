import 'package:equatable/equatable.dart';

class AddressEntity extends Equatable {
  final String id;
  final String label;
  final String recipientName;
  final String phone;
  final String governorate;
  final String area;
  final String street;
  final String building;
  final String floor;
  final String apartment;
  final String landmark;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  const AddressEntity({
    required this.id,
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.governorate,
    required this.area,
    required this.street,
    required this.building,
    this.floor = '',
    this.apartment = '',
    this.landmark = '',
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  bool get hasGps => latitude != null && longitude != null;

  String get shortSummary {
    final parts = <String>[
      if (street.isNotEmpty) street,
      if (building.isNotEmpty) 'Bldg $building',
      if (area.isNotEmpty) area,
      if (governorate.isNotEmpty) governorate,
    ];
    return parts.join(', ');
  }

  String get fullFormatted {
    final details = <String>[
      '$governorate - $area',
      if (street.isNotEmpty) street,
      'Building: $building${floor.isNotEmpty ? ', Floor: $floor' : ''}${apartment.isNotEmpty ? ', Apt: $apartment' : ''}',
      if (landmark.isNotEmpty) 'Landmark: $landmark',
      'Phone: $phone',
    ];
    return details.join('\n');
  }

  AddressEntity copyWith({
    String? id,
    String? label,
    String? recipientName,
    String? phone,
    String? governorate,
    String? area,
    String? street,
    String? building,
    String? floor,
    String? apartment,
    String? landmark,
    double? latitude,
    double? longitude,
    bool? isDefault,
  }) {
    return AddressEntity(
      id: id ?? this.id,
      label: label ?? this.label,
      recipientName: recipientName ?? this.recipientName,
      phone: phone ?? this.phone,
      governorate: governorate ?? this.governorate,
      area: area ?? this.area,
      street: street ?? this.street,
      building: building ?? this.building,
      floor: floor ?? this.floor,
      apartment: apartment ?? this.apartment,
      landmark: landmark ?? this.landmark,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  @override
  List<Object?> get props => [
    id,
    label,
    recipientName,
    phone,
    governorate,
    area,
    street,
    building,
    floor,
    apartment,
    landmark,
    latitude,
    longitude,
    isDefault,
  ];
}
