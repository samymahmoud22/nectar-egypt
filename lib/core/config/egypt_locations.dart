class EgyptZone {
  final String name;
  final String arabicName;
  final double standardDeliveryFee;
  final double expressDeliveryFee;
  final List<String> areas;

  const EgyptZone({
    required this.name,
    required this.arabicName,
    required this.standardDeliveryFee,
    required this.expressDeliveryFee,
    required this.areas,
  });
}

class EgyptLocations {
  EgyptLocations._();

  static const List<EgyptZone> zones = [
    EgyptZone(
      name: 'Cairo',
      arabicName: 'القاهرة',
      standardDeliveryFee: 35.0,
      expressDeliveryFee: 65.0,
      areas: [
        'Nasr City',
        'Maadi',
        'Heliopolis',
        'New Cairo (5th Settlement)',
        'Zamalek',
        'Rehab City',
        'Madinaty',
        'Shubra',
        'Mokattam',
      ],
    ),
    EgyptZone(
      name: 'Giza',
      arabicName: 'الجيزة',
      standardDeliveryFee: 40.0,
      expressDeliveryFee: 70.0,
      areas: [
        'Dokki',
        'Mohandessin',
        'Sheikh Zayed',
        '6th of October',
        'Haram',
        'Faisal',
        'Hadayek Al Ahram',
      ],
    ),
    EgyptZone(
      name: 'Alexandria',
      arabicName: 'الإسكندرية',
      standardDeliveryFee: 50.0,
      expressDeliveryFee: 85.0,
      areas: [
        'Smouha',
        'Miami',
        'Stanley',
        'Loran',
        'Sidi Gaber',
        'Gleem',
        'Borg El Arab',
      ],
    ),
    EgyptZone(
      name: 'Qalyubia',
      arabicName: 'القليوبية',
      standardDeliveryFee: 45.0,
      expressDeliveryFee: 80.0,
      areas: [
        'Banha',
        'Obour City',
        'Shubra El Kheima',
        'Qalyub',
      ],
    ),
    EgyptZone(
      name: 'Delta & Canal',
      arabicName: 'الدلتا والقناة',
      standardDeliveryFee: 60.0,
      expressDeliveryFee: 100.0,
      areas: [
        'Mansoura',
        'Tanta',
        'Zagazig',
        'Ismailia',
        'Port Said',
        'Suez',
      ],
    ),
  ];

  static EgyptZone findZone(String zoneName) {
    return zones.firstWhere(
      (z) => z.name.toLowerCase() == zoneName.toLowerCase(),
      orElse: () => zones.first,
    );
  }

  static double deliveryFeeFor({
    required String zoneName,
    required bool isExpress,
  }) {
    final zone = findZone(zoneName);
    return isExpress ? zone.expressDeliveryFee : zone.standardDeliveryFee;
  }
}
