import 'package:material_ui/material_ui.dart';

import 'screens/debug/spike_screen.dart';
import 'utils/constants.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(
    title: AppConstants.appName,
    home: SpikeScreen(),
  ));
}
