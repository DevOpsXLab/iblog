import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/env.dart';
import '../../../shared/http/page.dart';
import '../../../shared/providers.dart';
import '../domain/engagement.dart';
import '../infrastructure/engagement_repository.dart';

/// Server-sent events over a streamed GET. Calls `onEvent` per message,
/// reconnects with exponential backoff, closes while the app is in the
/// background (battery) and reopens on resume. The URL is re-resolved per
/// connect because notification tickets are single-use.
class EventStream with WidgetsBindingObserver {
  EventStream(this.url, this.onEvent, {Dio? dio}) : _dio = dio ?? Dio() {
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  final Future<String> Function() url;
  final void Function() onEvent;
  final Dio _dio;
  CancelToken? _cancel;
  Timer? _timer;
  Duration _delay = firstDelay;
  bool _stopped = false;
  bool _active = true;

  Future<void> _open() async {
    _timer?.cancel();
    if (_stopped || !_active || _cancel != null) return;
    final cancel = _cancel = CancelToken();
    try {
      final r = await _dio.get<ResponseBody>(
        await url(),
        options: Options(responseType: ResponseType.stream, headers: {'Accept': 'text/event-stream'}),
        cancelToken: cancel,
      );
      _delay = firstDelay;
      final lines = r.data!.stream.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter());
      var hasData = false;
      await for (final line in lines) {
        if (line.startsWith('data:')) hasData = true;
        if (line.isEmpty && hasData) {
          hasData = false;
          onEvent();
        }
      }
    } catch (_) {
      // Network error or cancel: fall through to retry.
    }
    if (identical(_cancel, cancel)) _cancel = null;
    _retry();
  }

  void _retry() {
    if (_stopped || !_active) return;
    _delay = nextDelay(_delay);
    _timer = Timer(_delay, _open);
  }

  void _close() {
    _timer?.cancel();
    _cancel?.cancel();
    _cancel = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _active) return;
    _active = active;
    if (active) {
      _delay = firstDelay;
      _open();
      onEvent(); // catch up on anything missed while backgrounded
    } else {
      _close();
    }
  }

  void dispose() {
    _stopped = true;
    WidgetsBinding.instance.removeObserver(this);
    _close();
  }
}

/// Unread notification count; refreshed live over SSE while signed in.
final unreadCountProvider = FutureProvider<int>((ref) async {
  if (!ref.watch(signedInProvider)) return 0;
  final r = await ref.watch(engagementRepositoryProvider).notifications(const PageRequest(limit: 1));
  return r.unread;
});

/// Bumped on every live notification so open lists can reload.
final notificationsTickProvider = NotifierProvider<_Tick, int>(_Tick.new);

class _Tick extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

/// Keeps a live notification stream open while signed in (single-use ticket, never the token).
final liveNotificationsProvider = Provider<void>((ref) {
  if (!ref.watch(signedInProvider)) return;
  final repo = ref.watch(engagementRepositoryProvider);
  final s = EventStream(
    () async => '$apiBase/me/notifications/stream?ticket=${Uri.encodeQueryComponent(await repo.streamTicket())}',
    () {
      ref.invalidate(unreadCountProvider);
      ref.read(notificationsTickProvider.notifier).bump();
    },
  );
  ref.onDispose(s.dispose);
});
