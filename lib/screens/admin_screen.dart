import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../utils/app_state.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<AppUser> _users = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    final users = await context.read<AppState>().getAllUsers();
    setState(() => _users = users);
  }

  @override
  Widget build(BuildContext context) {
    final logs = context.watch<AppState>().sosLogs;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Dashboard'),
          bottom: const TabBar(
            indicatorColor: Color(0xFFD81B60),
            labelColor: Color(0xFFD81B60),
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(text: 'Registered Users', icon: Icon(Icons.people)),
              Tab(text: 'SOS Alerts', icon: Icon(Icons.warning_amber)),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await context.read<AppState>().logout();
                if (context.mounted) {
                  Navigator.pushReplacementNamed(context, '/login');
                }
              },
            ),
          ],
        ),
        body: TabBarView(
          children: [
            // Users tab
            _users.isEmpty
                ? const Center(child: Text('No users registered yet.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _users.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final u = _users[i];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFD81B60),
                            child: Text(u.name.isNotEmpty
                                ? u.name[0].toUpperCase()
                                : '?'),
                          ),
                          title: Text(u.name),
                          subtitle: Text('${u.email} • ${u.phone}'),
                          trailing: u.isAdmin
                              ? const Chip(label: Text('Admin'))
                              : null,
                        ),
                      );
                    },
                  ),

            // SOS Alerts tab
            logs.isEmpty
                ? const Center(child: Text('No SOS alerts triggered yet.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: logs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final log = logs[i];
                      return Card(
                        color: Colors.red[50],
                        child: ListTile(
                          leading: const Icon(Icons.warning_amber_rounded,
                              color: Colors.red),
                          title: Text('${log.userName} triggered SOS'),
                          subtitle: Text(
                            '${DateFormat('MMM d, y • h:mm a').format(log.time)}\n'
                            'Lat: ${log.latitude.toStringAsFixed(4)}, '
                            'Lng: ${log.longitude.toStringAsFixed(4)}',
                          ),
                          isThreeLine: true,
                          trailing: Chip(
                            label: Text(log.status),
                            backgroundColor: Colors.green[100],
                          ),
                        ),
                      );
                    },
                  ),
          ],
        ),
      ),
    );
  }
}
