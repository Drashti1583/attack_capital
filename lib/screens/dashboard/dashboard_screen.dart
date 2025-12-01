import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../home_screen.dart';
import '../patients/patients_list_screen.dart';
import '../settings/settings_screen.dart';
import '../../models/patient.dart';
import '../../models/session.dart';

final _patientsBoxProvider = Provider<Box<Patient>>((ref) {
  if (Hive.isBoxOpen('patients')) {
    return Hive.box<Patient>('patients');
  }
  throw StateError('patients box not opened');
});

final _sessionsBoxProvider = Provider<Box<Session>>((ref) {
  if (Hive.isBoxOpen('sessions')) {
    return Hive.box<Session>('sessions');
  }
  throw StateError('sessions box not opened');
});

final totalPatientsProvider = Provider<int>((ref) {
  final box = ref.watch(_patientsBoxProvider);
  return box.length;
});

final activeSessionsProvider = Provider<int>((ref) {
  final box = ref.watch(_sessionsBoxProvider);
  return box.values.where((s) => s.isActive).length;
});

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final totalPatients = ref.watch(totalPatientsProvider);
    final activeSessions = ref.watch(activeSessionsProvider);

    final pages = <Widget>[
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total patients'),
                    Text(
                      '$totalPatients',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Active sessions'),
                    Text(
                      '$activeSessions',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 0),
          const Expanded(child: HomeScreen()),
        ],
      ),
      const PatientsListScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (value) {
          setState(() {
            _index = value;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people),
            label: 'Patients',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
