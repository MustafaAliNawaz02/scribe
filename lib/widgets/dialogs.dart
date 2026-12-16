import 'package:material_ui/material_ui.dart';

/// Short message at the bottom of the screen.
void showSnack(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}

/// Yes/no dialog. Returns true only when confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Single text field dialog with validation. Returns the trimmed value or null.
Future<String?> textInputDialog(
  BuildContext context, {
  required String title,
  String initial = '',
  String? label,
  String? helper,
  int? maxLength,
  int maxLines = 1,
  bool obscure = false,
  String confirmLabel = 'Save',
  String? Function(String?)? validator,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _TextInputDialog(
      title: title,
      initial: initial,
      label: label,
      helper: helper,
      maxLength: maxLength,
      maxLines: maxLines,
      obscure: obscure,
      confirmLabel: confirmLabel,
      validator: validator,
    ),
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.initial,
    this.label,
    this.helper,
    this.maxLength,
    required this.maxLines,
    required this.obscure,
    required this.confirmLabel,
    this.validator,
  });

  final String title;
  final String initial;
  final String? label;
  final String? helper;
  final int? maxLength;
  final int maxLines;
  final bool obscure;
  final String confirmLabel;
  final String? Function(String?)? validator;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.pop(context, _controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          obscureText: widget.obscure,
          maxLength: widget.maxLength,
          minLines: 1,
          maxLines: widget.obscure ? 1 : widget.maxLines,
          decoration: InputDecoration(labelText: widget.label, helperText: widget.helper, helperMaxLines: 3),
          validator: widget.validator,
          onFieldSubmitted: widget.maxLines == 1 ? (_) => _submit() : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}
