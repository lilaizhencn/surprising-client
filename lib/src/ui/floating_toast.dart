import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'theme/tokens.dart';

enum ClientToastTone { info, success, warning, error }

OverlayEntry? _activeToastEntry;
Timer? _activeToastTimer;

/// Unified top-center 4-second floating toast matching Web's FloatingToast.
/// Never shifts page layout and uses a solid opaque elevated surface.
void showClientToast(
  BuildContext context,
  String message, {
  ClientToastTone tone = ClientToastTone.info,
  Duration duration = const Duration(seconds: 4),
}) {
  final trimmed = message.trim();
  if (trimmed.isEmpty) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(trimmed)));
    return;
  }

  _dismissActiveToast();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _FloatingToastOverlay(
      message: trimmed,
      tone: tone,
      onDismiss: () {
        if (_activeToastEntry == entry) {
          _dismissActiveToast();
        } else if (entry.mounted) {
          entry.remove();
        }
      },
    ),
  );

  _activeToastEntry = entry;
  overlay.insert(entry);
  _activeToastTimer = Timer(duration, () {
    if (_activeToastEntry == entry) {
      _dismissActiveToast();
    }
  });
}

void _dismissActiveToast() {
  _activeToastTimer?.cancel();
  _activeToastTimer = null;
  final current = _activeToastEntry;
  _activeToastEntry = null;
  if (current != null && current.mounted) {
    current.remove();
  }
}

class _FloatingToastOverlay extends StatelessWidget {
  const _FloatingToastOverlay({
    required this.message,
    required this.tone,
    required this.onDismiss,
  });

  final String message;
  final ClientToastTone tone;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (accent, icon) = switch (tone) {
      ClientToastTone.success => (tokens.upBase, Icons.check_circle_outline),
      ClientToastTone.warning => (tokens.warning, Icons.warning_amber_rounded),
      ClientToastTone.error => (tokens.downBase, Icons.error_outline),
      ClientToastTone.info => (colors.primary, Icons.info_outline),
    };
    final surfaceBg = isDark ? tokens.bgElevated2 : colors.surfaceContainer;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            SurprisingTokens.space4,
            SurprisingTokens.space2,
            SurprisingTokens.space4,
            0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Material(
                color: Colors.transparent,
                child: GestureDetector(
                  onTap: onDismiss,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SurprisingTokens.space4,
                      vertical: SurprisingTokens.space3,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceBg,
                      borderRadius: BorderRadius.circular(
                        SurprisingTokens.radiusSm,
                      ),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.72),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.36),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 18, color: accent),
                        const SizedBox(width: SurprisingTokens.space2),
                        Flexible(
                          child: Text(
                            message,
                            style: TextStyle(
                              fontSize: SurprisingTokens.textSm,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurface,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
