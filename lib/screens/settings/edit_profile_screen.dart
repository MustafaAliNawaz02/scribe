import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/job_providers.dart';
import '../../providers/transcript_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../utils/validators.dart';
import '../../widgets/dialogs.dart';

/// Avatar (camera/gallery, uploaded to Supabase), display name and email.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, success);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePhoto() async {
    final camera = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take photo'),
            onTap: () => Navigator.pop(sheet, true),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(sheet, false),
          ),
        ]),
      ),
    );
    if (camera == null) return;
    final images = ref.read(imageServiceProvider);
    final file = camera ? await images.pickFromCamera() : (await images.pickFromGallery()).firstOrNull;
    if (file == null) return;
    await _run(() => ref.read(profileRepositoryProvider).updateAvatar(file), 'Photo updated');
  }

  Future<void> _editName(String current) async {
    final name = await textInputDialog(context,
        title: 'Name', initial: current, maxLength: AuthConstants.maxNameLength, validator: Validators.name);
    if (name == null || name == current) return;
    await _run(() => ref.read(profileRepositoryProvider).updateName(name), 'Name updated');
  }

  Future<void> _editEmail(String current) async {
    final repo = ref.read(profileRepositoryProvider);
    if (!repo.hasPassword) {
      showSnack(context, 'This account signs in with Google; change the email in your Google account.');
      return;
    }
    final email = await textInputDialog(context,
        title: 'New email', initial: current, validator: Validators.email, confirmLabel: 'Next');
    if (email == null || email == current || !mounted) return;
    final password = await textInputDialog(context,
        title: 'Confirm your password',
        obscure: true,
        label: 'Current password',
        confirmLabel: 'Send link',
        validator: (v) => (v ?? '').isEmpty ? 'Password is required' : null);
    if (password == null) return;
    await _run(() => repo.changeEmail(email, password),
        'Check $email and tap the link to finish changing your email.');
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProfileProvider).value;
    final theme = Theme.of(context);
    final name = user?.displayName ?? '';
    final photo = user?.photoURL;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.all(UiConstants.pagePadding), children: [
        Center(
          child: Stack(children: [
            CircleAvatar(
              radius: LayoutConstants.avatarRadius * 1.4,
              backgroundImage: photo == null ? null : NetworkImage(photo),
              child: photo == null ? const Icon(Icons.person, size: 56) : null,
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: IconButton.filled(
                tooltip: 'Change photo',
                icon: const Icon(Icons.photo_camera_outlined),
                onPressed: _busy ? null : _changePhoto,
              ),
            ),
          ]),
        ),
        if (_busy) ...[
          const SizedBox(height: UiConstants.fieldGap),
          const LinearProgressIndicator(),
        ],
        const SizedBox(height: UiConstants.pagePadding),
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: Text('Name', style: theme.textTheme.labelMedium),
          subtitle: Text(name.isEmpty ? 'Not set' : name, style: theme.textTheme.bodyLarge),
          trailing: const Icon(Icons.edit_outlined),
          onTap: _busy ? null : () => _editName(name),
        ),
        ListTile(
          leading: const Icon(Icons.email_outlined),
          title: Text('Email', style: theme.textTheme.labelMedium),
          subtitle: Text(user?.email ?? '', style: theme.textTheme.bodyLarge),
          trailing: const Icon(Icons.edit_outlined),
          onTap: _busy ? null : () => _editEmail(user?.email ?? ''),
        ),
        ListTile(
          leading: Icon(user?.emailVerified ?? false ? Icons.verified_outlined : Icons.mark_email_unread_outlined),
          title: Text(user?.emailVerified ?? false ? 'Email verified' : 'Email not verified'),
          trailing: user?.emailVerified ?? true
              ? null
              : TextButton(
                  onPressed: _busy ? null : () => _run(() => user!.sendEmailVerification(), 'Verification email sent'),
                  child: const Text('Send link'),
                ),
        ),
      ]),
    );
  }
}
