import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../utils/app_state.dart';
import 'sos_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;

    final modules = [
      _ModuleItem('Safe Route Finder', Icons.alt_route, '/safe-route',
          'Find the safest path to your destination'),
      _ModuleItem('Live Location', Icons.my_location, '/live-location',
          'Share your real-time location'),
      _ModuleItem('Nearby Help', Icons.local_hospital, '/emergency-services',
          'Police stations, hospitals & safe places'),
      _ModuleItem('Emergency Contacts', Icons.contacts, '/contacts',
          'Manage trusted contacts'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Women Safety App'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              await context.read<AppState>().logout();
              if (context.mounted) {
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Hi, ${user?.name ?? 'there'} 👋',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const Text('Stay safe. Help is one tap away.'),
              const SizedBox(height: 20),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  // 🔥 Fix 1: Aspect ratio maathiyachu (1.05 la irunthu 0.85)
                  // Ithu card-ku neraya height tharum, so overflow aagathu
                  childAspectRatio: 0.85,
                  children: modules
                      .map((m) => _ModuleCard(item: m))
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.red,
        icon: const Icon(Icons.warning_amber_rounded),
        label: const Text('SOS'),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SosScreen()),
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

class _ModuleItem {
  final String title;
  final IconData icon;
  final String route;
  final String subtitle;
  _ModuleItem(this.title, this.icon, this.route, this.subtitle);
}

class _ModuleCard extends StatelessWidget {
  final _ModuleItem item;
  const _ModuleCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pushNamed(context, item.route),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(item.icon, color: const Color(0xFFD81B60), size: 32),
              const Spacer(),
              // 🔥 Fix 2: Text perusa iruntha cut aagi '...' nu varum
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              // 🔥 Fix 3: Subtitle-um max 2 lines kulla fix aagidum
              Text(
                item.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}