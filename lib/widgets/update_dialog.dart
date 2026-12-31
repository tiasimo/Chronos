import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/app_updater.dart';
import 'glass_card.dart';

Future<void> showUpdateDialog(
  BuildContext context,
  AppUpdaterService updater,
  AppUpdateInfo info,
) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !updater.downloading,
    builder: (_) => _UpdateDialog(updater: updater, info: info),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.updater, required this.info});
  final AppUpdaterService updater;
  final AppUpdateInfo info;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  String? _error;

  Future<void> _start() async {
    setState(() => _error = null);
    final err = await widget.updater.downloadAndInstall(widget.info);
    if (!mounted) return;
    if (err != null) {
      setState(() => _error = err);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.updater,
      builder: (context, _) {
        final u = widget.updater;
        final info = widget.info;
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ChronosGlass(
            radius: 24,
            borderColor: ChronosColors.accent.withValues(alpha: 0.55),
            tintColor: const Color(0xFF0C1226),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [ChronosColors.accent, ChronosColors.sky],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.system_update_rounded, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'AGGIORNAMENTO DISPONIBILE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: ChronosColors.sky,
                            ),
                          ),
                          Text(
                            'Chronos v${info.version}',
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                    if (info.sizeMb.isNotEmpty)
                      ChronosPill(label: info.sizeMb, color: ChronosColors.star),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Versione installata: ${u.currentLabel}',
                  style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 160),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.30),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ChronosColors.stroke),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      info.notes,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: ChronosColors.textDim,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
                if (u.downloading) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      minHeight: 7,
                      value: u.downloadProgress > 0 ? u.downloadProgress : null,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation(ChronosColors.sky),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    u.statusMessage,
                    style: const TextStyle(fontSize: 12, color: ChronosColors.sky),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(fontSize: 12, color: ChronosColors.rose, height: 1.35),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (!u.downloading)
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Più tardi'),
                      ),
                    const Spacer(),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ChronosColors.emerald,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: u.downloading ? null : _start,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: Text(u.downloading ? 'Scaricamento...' : 'Aggiorna ora'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
