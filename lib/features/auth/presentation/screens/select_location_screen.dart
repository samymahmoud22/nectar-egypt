import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/egypt_locations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../products/presentation/screens/main_navigation_screen.dart';
import '../cubit/auth_cubit.dart';

class SelectLocationScreen extends StatefulWidget {
  final bool returnToPrevious;

  const SelectLocationScreen({super.key, this.returnToPrevious = false});

  @override
  State<SelectLocationScreen> createState() => _SelectLocationScreenState();
}

class _SelectLocationScreenState extends State<SelectLocationScreen> {
  String _selectedZone = EgyptLocations.zones.first.name;
  String _selectedArea = EgyptLocations.zones.first.areas.first;

  @override
  void initState() {
    super.initState();
    _loadCurrent();
  }

  Future<void> _loadCurrent() async {
    final prefs = await SharedPreferences.getInstance();
    final savedZone = prefs.getString('selected_zone');
    final savedArea = prefs.getString('selected_area');
    if (savedZone != null && mounted) {
      final zone = EgyptLocations.findZone(savedZone);
      setState(() {
        _selectedZone = zone.name;
        _selectedArea = (savedArea != null && zone.areas.contains(savedArea))
            ? savedArea
            : zone.areas.first;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentZone = EgyptLocations.findZone(_selectedZone);
    final currentAreas = currentZone.areas;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: widget.returnToPrevious
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
        automaticallyImplyLeading: widget.returnToPrevious,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: 180,
                  height: 140,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    size: 76,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              const Center(
                child: Text(
                  'Select Your Location',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Choose your governorate & area in Egypt\nfor accurate delivery fees & timing',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.greyText.withValues(alpha: 0.85),
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 36),
              const Text(
                'Governorate / Zone',
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.greyText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              DropdownButtonFormField<String>(
                key: ValueKey('zone-$_selectedZone'),
                initialValue: _selectedZone,
                items: EgyptLocations.zones.map((zone) {
                  return DropdownMenuItem<String>(
                    value: zone.name,
                    child: Text('${zone.name} (${zone.arabicName})'),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val == null) return;
                  final zone = EgyptLocations.findZone(val);
                  setState(() {
                    _selectedZone = zone.name;
                    _selectedArea = zone.areas.first;
                  });
                },
                decoration: const InputDecoration(
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Your Area',
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.greyText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              DropdownButtonFormField<String>(
                key: ValueKey('area-$_selectedZone-$_selectedArea'),
                initialValue: _selectedArea,
                items: currentAreas.map((area) {
                  return DropdownMenuItem<String>(
                    value: area,
                    child: Text(area),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val == null) return;
                  setState(() {
                    _selectedArea = val;
                  });
                },
                decoration: const InputDecoration(
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Standard Delivery: EGP ${currentZone.standardDeliveryFee.toStringAsFixed(0)}  •  Express: EGP ${currentZone.expressDeliveryFee.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    final authCubit = context.read<AuthCubit>();
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('selected_zone', _selectedZone);
                    await prefs.setString('selected_area', _selectedArea);
                    await authCubit.updateLocation(
                      zone: _selectedZone,
                      area: _selectedArea,
                    );

                    if (widget.returnToPrevious) {
                      navigator.pop(true);
                    } else {
                      navigator.pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const MainNavigationScreen(),
                        ),
                        (route) => false,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(19),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Submit',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
