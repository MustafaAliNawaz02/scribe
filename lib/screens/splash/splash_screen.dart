import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../utils/constants.dart';

/// Shown until the first auth event; the router then redirects.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) => const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppConstants.appName, style: TextStyle(fontSize: 32)),
              SizedBox(height: UiConstants.fieldGap),
              CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
