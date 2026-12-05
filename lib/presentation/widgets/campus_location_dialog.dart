import 'package:flutter/material.dart';
import '../../domain/entities/app_settings.dart';
import '../viewmodels/settings_viewmodel.dart';

/// Shared dialog allowing users to configure their College / Campus geofence coordinates.
Future<void> showCampusLocationDialog(
  BuildContext context,
  SettingsViewModel settingsVm,
  AppSettings settings,
) async {
  final nameCtrl = TextEditingController(text: settings.campusName);
  final latCtrl =
      TextEditingController(text: settings.campusLatitude.toStringAsFixed(4));
  final lngCtrl =
      TextEditingController(text: settings.campusLongitude.toStringAsFixed(4));
  final radCtrl =
      TextEditingController(text: settings.campusRadiusMeters.round().toString());

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Campus Geofence'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Campus Name'),
            ),
            TextField(
              controller: latCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(labelText: 'Latitude'),
            ),
            TextField(
              controller: lngCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(labelText: 'Longitude'),
            ),
            TextField(
              controller: radCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Radius (meters)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final lat = double.tryParse(latCtrl.text) ?? settings.campusLatitude;
            final lng = double.tryParse(lngCtrl.text) ?? settings.campusLongitude;
            final rad =
                double.tryParse(radCtrl.text) ?? settings.campusRadiusMeters;
            settingsVm.updateCampusLocation(
              name: nameCtrl.text.trim().isEmpty
                  ? settings.campusName
                  : nameCtrl.text.trim(),
              latitude: lat,
              longitude: lng,
              radiusMeters: rad.clamp(50.0, 5000.0),
            );
            Navigator.of(ctx).pop();
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
