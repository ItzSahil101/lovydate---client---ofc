import 'package:flutter/material.dart';
import '../network/connection_recovery.dart';

/// Keeps navigation, message drafts and loaded profiles alive behind the
/// connection screen, then reveals them again as soon as requests can resume.
class ConnectionGate extends StatefulWidget {
  final ConnectionRecovery connection;
  final Widget child;

  const ConnectionGate({super.key, required this.connection, required this.child});

  @override
  State<ConnectionGate> createState() => _ConnectionGateState();
}

class _ConnectionGateState extends State<ConnectionGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.connection.retryNow();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.connection,
    builder: (context, _) => Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: widget.connection.isOffline,
          child: IgnorePointer(
            ignoring: widget.connection.isOffline,
            child: widget.child,
          ),
        ),
        if (widget.connection.isOffline)
          Positioned.fill(
            child: Material(
              color: const Color(0xFFFAF7F4),
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 58, color: Color(0xFFFF6A2A)),
                        const SizedBox(height: 20),
                        const Text('Internet connection issue', textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        const Text('Unable to connect. Please check your internet.',
                          textAlign: TextAlign.center),
                        const SizedBox(height: 20),
                        const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFFF6A2A))),
                        const SizedBox(height: 12),
                        const Text('Retrying automatically...'),
                        const SizedBox(height: 12),
                        TextButton(onPressed: widget.connection.retryNow, child: const Text('Retry now')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
