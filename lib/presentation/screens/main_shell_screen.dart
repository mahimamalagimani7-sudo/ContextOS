import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../viewmodels/context_os_viewmodel.dart';
import '../widgets/voice_control_sheet.dart';
import 'analytics_screen.dart';
import 'context_detection_screen.dart';
import 'home_dashboard_screen.dart';
import 'policy_management_screen.dart';
import 'sensor_monitor_screen.dart';
import 'settings_screen.dart';

/// Root Material 3 navigation shell hosting the core adaptive tabs,
/// Voice Control Layer trigger, and Settings route.
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  int _selectedIndex = 0;

  static const _titles = [
    'Executive Dashboard',
    'Sensor Monitor',
    'Context Engine',
    'Policy Manager',
    'Analytics & Green Score',
  ];

  void _openVoiceControl() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => VoiceControlSheet(
        onShowRecommendations: () {
          setState(() => _selectedIndex = 0);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMonitoring = ref.watch(contextOsViewModelProvider).isMonitoring;

    final screens = [
      HomeDashboardScreen(onOpenVoiceControl: _openVoiceControl),
      const SensorMonitorScreen(),
      const ContextDetectionScreen(),
      const PolicyManagementScreen(),
      const AnalyticsScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Voice Control',
            icon: const Icon(Icons.mic_none_rounded),
            onPressed: _openVoiceControl,
          ),
          IconButton(
            tooltip: isMonitoring ? 'Pause Monitoring' : 'Resume Monitoring',
            icon: Icon(
              isMonitoring
                  ? Icons.pause_circle_outline_rounded
                  : Icons.play_circle_outline_rounded,
            ),
            onPressed: () => ref
                .read(contextOsViewModelProvider.notifier)
                .toggleMonitoring(!isMonitoring),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      floatingActionButton: _selectedIndex == 3
          ? null
          : FloatingActionButton.small(
              tooltip: 'Voice Command',
              onPressed: _openVoiceControl,
              child: const Icon(Icons.mic_rounded),
            ),
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.sensors_outlined),
            selectedIcon: Icon(Icons.sensors_rounded),
            label: 'Sensors',
          ),
          NavigationDestination(
            icon: Icon(Icons.psychology_outlined),
            selectedIcon: Icon(Icons.psychology_rounded),
            label: 'Context',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Policies',
          ),
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics_rounded),
            label: 'Analytics',
          ),
        ],
      ),
    );
  }
}
