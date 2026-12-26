import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'hardware.dart';

void main() => runApp(const JournalApp());

class JournalApp extends StatelessWidget {
  const JournalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tab == 0 ? 'Photo Journal' : 'Fitness')),
      // IndexedStack keeps both tabs alive, so tracking continues in the
      // background when the user switches to the journal
      body: IndexedStack(
        index: tab,
        children: const [JournalTab(), FitnessTab()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.photo_camera), label: 'Journal'),
          NavigationDestination(icon: Icon(Icons.directions_run), label: 'Fitness'),
        ],
      ),
    );
  }
}

// 5. Bonus: message shown when a permission is denied (or anything else fails)
void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(errorMessage(error))));
}

class JournalEntry {
  final String photoPath;
  final Position? position; // null if the location was not available

  JournalEntry(this.photoPath, this.position);

  String get locationText => position == null
      ? 'Location unavailable'
      : 'Lat: ${position!.latitude.toStringAsFixed(5)}, '
          'Lng: ${position!.longitude.toStringAsFixed(5)}';
}

class JournalTab extends StatefulWidget {
  const JournalTab({super.key});

  @override
  State<JournalTab> createState() => _JournalTabState();
}

class _JournalTabState extends State<JournalTab> {
  final List<JournalEntry> entries = []; // 3. newest entry first
  bool loading = false;

  Future<void> addEntry() async {
    setState(() => loading = true);
    try {
      final photo = await takePhoto();
      if (photo == null) return; // user cancelled the camera

      Position? position;
      try {
        position = await getLocation();
      } catch (e) {
        // Keep the photo even when there is no location
        if (mounted) showError(context, e);
      }

      if (!mounted) return;
      setState(() => entries.insert(0, JournalEntry(photo.path, position)));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton.icon(
            onPressed: loading ? null : addEntry,
            icon: const Icon(Icons.camera_alt),
            label: Text(loading ? 'Please wait...' : 'Take photo'),
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? const Center(child: Text('No entries yet'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: entries.length,
                  itemBuilder: (_, i) => entryCard(entries[i]),
                ),
        ),
      ],
    );
  }

  // 1 + 2. The photo with its latitude and longitude underneath
  Widget entryCard(JournalEntry entry) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Image(
            // In the browser the photo path is a URL, not a file
            image: kIsWeb
                ? NetworkImage(entry.photoPath)
                : FileImage(File(entry.photoPath)) as ImageProvider,
            height: 250,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(entry.locationText),
          ),
        ],
      ),
    );
  }
}

// 4. Fitness: adds up the meters between each two positions
class FitnessTab extends StatefulWidget {
  const FitnessTab({super.key});

  @override
  State<FitnessTab> createState() => _FitnessTabState();
}

class _FitnessTabState extends State<FitnessTab> {
  StreamSubscription<Position>? subscription;
  Position? last;
  double totalMeters = 0;
  bool starting = false;

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Future<void> start() async {
    setState(() => starting = true);
    try {
      await checkLocationPermission();
      if (!mounted) return;
      setState(() {
        totalMeters = 0;
        last = null;
        subscription = trackLocation().listen(onPosition, onError: (Object e) {
          if (!mounted) return;
          // A lost GPS signal is temporary, so keep tracking in that case
          if (e is! PositionUpdateException) stop();
          showError(context, e);
        });
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => starting = false);
    }
  }

  void onPosition(Position position) {
    final meters = last == null ? 0.0 : metersBetween(last!, position);
    // Browsers ignore distanceFilter, so skip small GPS jumps here as well
    if (last != null && meters < 10) return;
    setState(() {
      totalMeters += meters;
      last = position;
    });
  }

  void stop() {
    subscription?.cancel();
    setState(() => subscription = null);
  }

  @override
  Widget build(BuildContext context) {
    final tracking = subscription != null;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Total distance'),
          Text(
            '${totalMeters.toStringAsFixed(1)} m',
            style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: starting ? null : (tracking ? stop : start),
            icon: Icon(tracking ? Icons.stop : Icons.play_arrow),
            label: Text(tracking ? 'Stop' : 'Start'),
          ),
        ],
      ),
    );
  }
}
