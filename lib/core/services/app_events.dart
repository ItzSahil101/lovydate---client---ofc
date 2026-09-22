import 'dart:async';

enum AppEvent {
  matchesChanged,
  conversationsChanged,
}

class AppEvents {
  AppEvents._();

  static final StreamController<AppEvent> _controller =
      StreamController<AppEvent>.broadcast(sync: true);

  static Stream<AppEvent> get stream => _controller.stream;

  static void emit(AppEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  static void matchCreated() {
    emit(AppEvent.matchesChanged);
    emit(AppEvent.conversationsChanged);
  }
}
