import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kantongmomo/core/theme.dart';
import 'package:kantongmomo/screens/connect_screen.dart';
import 'package:kantongmomo/services/monitor_services.dart';
import 'package:kantongmomo/services/nine_router_api.dart';
import 'package:kantongmomo/services/proxmox_service.dart';
import 'package:kantongmomo/services/remote_file_service.dart';
import 'package:kantongmomo/services/update_service.dart';
import 'package:kantongmomo/widgets/pin_pad_view.dart';

void main() {
  test('default theme preset is clean TransGood Momo', () {
    expect(AppThemes.byId(null).id, 'momo');
    expect(AppThemes.byId('unknown').id, 'momo');
    expect(AppThemes.momo.lightBackground, const Color(0xFFF4F4F5));
    expect(AppThemes.momo.seed, Palette.teal);
  });

  test('RemoteFileService recognizes user-scoped trash paths', () {
    expect(RemoteFileService.isTrashPath('/root/.kantongmomo_trash'), isTrue);
    expect(
      RemoteFileService.isTrashPath('/home/ubuntu/.kantongmomo_trash/123_a.txt'),
      isTrue,
    );
    expect(RemoteFileService.isTrashPath('/home/ubuntu/notes.txt'), isFalse);
  });

  test('SslService validates hosts and local/public IPs', () {
    expect(SslService.isValidHost('pve.example.com'), isTrue);
    expect(SslService.isValidHost('192.168.1.10'), isTrue);
    expect(SslService.isValidHost('100.64.0.1'), isTrue);
    expect(SslService.isValidHost('invalid host; rm -rf /'), isFalse);
  });

  test('NineRouterApi normalizes Base URLs cleanly', () {
    expect(
      NineRouterApi.normalizeBaseUrl('http://100.64.0.5:20128'),
      'http://100.64.0.5:20128/v1',
    );
    expect(
      NineRouterApi.normalizeBaseUrl('https://9router.example.com/v1/'),
      'https://9router.example.com/v1',
    );
    expect(
      NineRouterApi.normalizeBaseUrl('https://9router.example.com/v1/chat/completions'),
      'https://9router.example.com/v1',
    );
  });

  test('ProxmoxService parses qm list and pct list cleanly', () {
    const qmSample = '''
      VMID NAME                 STATUS     MEM(MB)    BOOTDISK(GB) PID
       100 ubuntu-prod          running    4096              32.00 1842
       101 win-lab              stopped    8192              64.00 0
    ''';
    const pctSample = '''
VMID       Status     Lock         Name
200        running                 nginx-edge
201        stopped                 pihole
    ''';
    final vms = ProxmoxService.parseQmList(qmSample);
    final cts = ProxmoxService.parsePctList(pctSample);
    expect(vms.length, 2);
    expect(vms.first.vmid, 100);
    expect(vms.first.running, isTrue);
    expect(cts.length, 2);
    expect(cts.first.name, 'nginx-edge');
    expect(cts.last.running, isFalse);
  });

  test('parseSshTarget supports dedicated port, -p flag, and host:port', () {
    final fromField = parseSshTarget('root@103.165.126.46', fallbackPort: 5656);
    expect(fromField.user, 'root');
    expect(fromField.host, '103.165.126.46');
    expect(fromField.port, 5656);
    expect(fromField.hasExplicitPort, isFalse);

    final withFlagBefore = parseSshTarget('ssh -p 5656 faris@103.165.126.46');
    expect(withFlagBefore.user, 'faris');
    expect(withFlagBefore.host, '103.165.126.46');
    expect(withFlagBefore.port, 5656);
    expect(withFlagBefore.hasExplicitPort, isTrue);

    final withCompactFlag = parseSshTarget('ssh root@10.0.0.5 -p2222');
    expect(withCompactFlag.user, 'root');
    expect(withCompactFlag.host, '10.0.0.5');
    expect(withCompactFlag.port, 2222);
    expect(withCompactFlag.hasExplicitPort, isTrue);

    final withColon = parseSshTarget('ubuntu@vps.domain.id:8022');
    expect(withColon.user, 'ubuntu');
    expect(withColon.host, 'vps.domain.id');
    expect(withColon.port, 8022);
    expect(withColon.hasExplicitPort, isTrue);
  });

  testWidgets('PinPadView enters 6 digits, handles backspace, and completes',
      (tester) async {
    String? completed;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: PinPadView(
            heading: 'Masukkan PIN',
            description: 'Gunakan PIN 6 digit.',
            onCompleted: (pin) => completed = pin,
          ),
        ),
      ),
    );

    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('0'));
    await tester.pump();
    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.tap(find.text('9'));
    await tester.pump(const Duration(milliseconds: 120));

    expect(completed, '134059');
  });

  test('UpdateService compares semantic versions accurately', () {
    expect(UpdateService.isNewer('v1.0.1', '1.0.0'), isTrue);
    expect(UpdateService.isNewer('1.1.0', '1.0.9'), isTrue);
    expect(UpdateService.isNewer('2.0.0', '1.9.9'), isTrue);
    expect(UpdateService.isNewer('v1.0.0', '1.0.0'), isFalse);
    expect(UpdateService.isNewer('1.0.0', '1.0.1'), isFalse);
    expect(UpdateService.isNewer('v1.0.0+2', '1.0.0'), isFalse);
  });
}
