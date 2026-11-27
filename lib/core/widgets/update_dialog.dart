import 'package:flutter/material.dart';

import '../services/app_update_service.dart';

Future<int?> showAppUpdateDialog(
  BuildContext context,
  AppUpdateInfo info,
) {
  return showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AppUpdateDialog(info: info),
  );
}

class _AppUpdateDialog extends StatefulWidget {
  final AppUpdateInfo info;

  const _AppUpdateDialog({required this.info});

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  static const Color _pink = Color(0xFFFF5B9D);
  static const Color _purple = Color(0xFF8757E8);

  Future<void> _chooseReminder() async {
    final hours = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Remind me later',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text('When should we remind you again?'),
        actions: [
          for (final hours in [1, 5, 10])
            TextButton(
              onPressed: () => Navigator.pop(context, hours),
              child: Text('$hours hour${hours == 1 ? '' : 's'}'),
            ),
        ],
      ),
    );

    if (hours != null && mounted) {
      Navigator.of(context).pop(hours);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final mandatory = info.isMandatory;

    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.85, end: 1),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) {
            return Transform.scale(
              scale: scale,
              child: child,
            );
          },
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: _purple.withValues(alpha: 0.16),
                  blurRadius: 35,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 116,
                  height: 116,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        _pink.withValues(alpha: 0.13),
                        _purple.withValues(alpha: 0.15),
                      ],
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.phone_android_rounded,
                        size: 67,
                        color: _purple,
                      ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [_pink, _purple],
                            ),
                          ),
                          child: const Icon(
                            Icons.system_update_rounded,
                            color: Colors.white,
                            size: 23,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 23),
                Text(
                  mandatory ? 'Update Required' : 'A New LovyDate Is Here!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF252238),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  mandatory
                      ? 'Please update LovyDate to continue using the app.'
                      : 'We have made LovyDate even better. Update now to enjoy the latest improvements and features.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: Color(0xFF777486),
                  ),
                ),
                const SizedBox(height: 17),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F3FF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        color: _purple,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Version ${info.latestVersion}',
                        style: const TextStyle(
                          color: _purple,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 53,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_pink, _purple],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: _purple.withValues(alpha: 0.25),
                          blurRadius: 13,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: () async {
                        await AppUpdateService.instance.openPlayStore();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.system_update_alt_rounded,
                              color: Colors.white),
                          SizedBox(width: 9),
                          Text(
                            'Update Now',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!mandatory) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _chooseReminder,
                    child: const Text(
                      'Remind me later',
                      style: TextStyle(
                        color: Color(0xFF777486),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

