import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/pigeon/host_api.dart';
import 'package:onexray/core/pigeon/messages.g.dart';

void main() {
  final waiting = NativeVpnCommandResult(
    state: NativeVpnCommandState.waitingForPlatformPermission,
  );
  final connected = NativeVpnCommandResult(
    state: NativeVpnCommandState.success,
    status: VpnStatus.connected,
  );
  PlatformPermissionResult permission(PlatformPermissionState state) =>
      PlatformPermissionResult(
        kind: PlatformPermissionKind.androidVpn,
        state: state,
      );

  setUp(() => AppHostApi.debugStartAsAndroid = true);
  tearDown(() => AppHostApi.debugStartAsAndroid = false);

  Future<(NativeVpnCommandResult, List<String>)> run(
    List<NativeVpnCommandResult> starts, [
    PlatformPermissionState answer = PlatformPermissionState.granted,
  ]) async {
    final calls = <String>[];
    final result = await AppHostApi.startWithPermission(
      start: () async {
        calls.add('start');
        return starts.removeAt(0);
      },
      request: () async {
        calls.add('request');
        return permission(answer);
      },
    );
    return (result, calls);
  }

  test('an authorized start never prompts', () async {
    final (result, calls) = await run([connected]);
    expect(result.status, VpnStatus.connected);
    expect(calls, ['start']);
  });

  test(
    'the first start prompts once and continues without another tap',
    () async {
      final (result, calls) = await run([waiting, connected]);
      expect(result.status, VpnStatus.connected);
      expect(calls, ['start', 'request', 'start']);
    },
  );

  test('a refusal is reported and does not start or ask again', () async {
    final (result, calls) = await run([
      waiting,
    ], PlatformPermissionState.denied);
    expect(result.state, NativeVpnCommandState.waitingForPlatformPermission);
    expect(result.permission?.state, PlatformPermissionState.denied);
    expect(calls, ['start', 'request']);
  });

  test('other platforms keep their own permission flow', () async {
    AppHostApi.debugStartAsAndroid = false;
    final (result, calls) = await run([waiting]);
    expect(result.state, NativeVpnCommandState.waitingForPlatformPermission);
    expect(calls, ['start']);
  });
}
