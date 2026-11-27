import 'package:flutter/material.dart';

import '../services/app_update_service.dart';
import 'update_dialog.dart';

class UpdateGate extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  const UpdateGate({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  bool _checking = false;
  bool _dialogVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowUpdate();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;

    // Never dismiss or replace an update dialog when returning
    // from the Play Store or another external application.
    if (_dialogVisible) return;

    _checkAndShowUpdate();
  }

  Future<void> _checkAndShowUpdate() async {
    if (_checking || _dialogVisible || !mounted) return;

    _checking = true;

    try {
      final service = AppUpdateService.instance;
      final info = await service.checkForUpdate();

      if (!mounted || info == null) return;

      final shouldShow = await service.shouldShowUpdate(info);

      if (!mounted || !shouldShow) return;

      _dialogVisible = true;

      while (mounted) {
        final reminderHours = await _presentUpdateDialog(info);

        if (!mounted) return;

        // Only the explicit Remind me later action
        // is allowed to close an optional update prompt.
        if (reminderHours != null && !info.isMandatory) {
          await service.remindLater(info.latestVersion, reminderHours);
          break;
        }

        // If anything unexpectedly dismisses the dialog,
        // display it again instead of silently hiding it.
        await Future<void>.delayed(const Duration(milliseconds: 300));

        if (!mounted) return;
      }
    } catch (e) {
      debugPrint('Update prompt error: $e');
    } finally {
      _dialogVisible = false;
      _checking = false;
    }
  }

  Future<int?> _presentUpdateDialog(AppUpdateInfo info) {
    final dialogContext = widget.navigatorKey.currentContext;

    if (dialogContext == null || !dialogContext.mounted) {
      return Future<int?>.value(null);
    }

    return showAppUpdateDialog(dialogContext, info);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

