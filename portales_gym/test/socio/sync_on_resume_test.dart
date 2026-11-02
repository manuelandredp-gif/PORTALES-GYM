import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/socio/sync_on_resume.dart';

void main() {
  testWidgets('resume drains once, handles failure and detaches on disposal', (
    tester,
  ) async {
    var calls = 0;
    final first = Completer<void>();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      SyncOnResume(
        synchronize: () async {
          calls++;
          if (calls == 1) {
            await first.future;
          } else {
            throw StateError('local storage unavailable');
          }
        },
        child: const SizedBox(),
      ),
    );
    Future<void> resume() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
    }

    await resume();
    await resume();
    expect(calls, 1);
    first.complete();
    await tester.pump();
    await resume();
    expect(calls, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await resume();
    expect(calls, 2);
  });
}
