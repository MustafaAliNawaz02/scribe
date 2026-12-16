import 'package:material_ui/material_ui.dart';

import '../../utils/constants.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lines = LegalText.privacy.split('\n').where((l) => l.trim().isNotEmpty).map((l) => l.replaceFirst('- ', ''));
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(padding: const EdgeInsets.all(UiConstants.fieldGap), children: [
        for (final l in lines)
          ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: Text(l),
          ),
      ]),
    );
  }
}
