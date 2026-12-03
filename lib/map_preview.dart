import 'package:material_ui/material_ui.dart';

import 'features/map/map_screen.dart';

void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF08111F),
      ),
      home: const MapScreen(),
    ),
  );
}
