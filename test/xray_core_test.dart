// Конфиги приложения обязано принимать то ядро Xray, что закреплено в tools/fetch_natives.sh.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:locman/core/link_parser.dart';
import 'package:locman/core/xray_config.dart';

void main() {
  test('ядро Xray принимает конфиги всех протоколов', () async {
    final version = Platform.environment['XRAY_VERSION'] ??
    RegExp(r'XRAY_LIB_VERSION:-(v[0-9.]+)')
        .firstMatch(File('tools/fetch_natives.sh').readAsStringSync())!
        .group(1)!;
    final dir = Directory.systemTemp.createTempSync('xray');
    Future<void> run(String cmd, List<String> args) async {
      final r = await Process.run(cmd, args);
      expect(r.exitCode, 0, reason: '$cmd: ${r.stdout}${r.stderr}');
    }

    await run('curl', [
      '-sSfL', '--retry', '3', '-o', '${dir.path}/x.zip',
      'https://github.com/XTLS/Xray-core/releases/download/$version/Xray-linux-64.zip',
    ]);
    await run('unzip', ['-oq', '${dir.path}/x.zip', 'xray', '-d', dir.path]);

    const id = '11111111-2222-3333-4444-555555555555';
    const reality = 'security=reality&sni=example.com&fp=chrome&pbk=Z84J2IelR9ch3k8VtlVhhs5ycBUlXA7wHBWcBrjqnAw&sid=ab';
    const tls = 'security=tls&sni=example.com';
    final vmess = base64.encode(utf8.encode(jsonEncode(
        {'v': '2', 'add': 'a.example.com', 'port': '443', 'id': id, 'net': 'ws', 'tls': 'tls', 'path': '/'})));
    final links = [
      'vless://$id@a.example.com:443?$reality&flow=xtls-rprx-vision&type=tcp#a',
      'vless://$id@a.example.com:443?$reality&type=xhttp&path=/x&mode=auto#a',
      'vless://$id@a.example.com:443?$reality&type=grpc&serviceName=s#a',
      'vless://$id@a.example.com:443?$tls&type=ws&path=/&host=a.example.com#a',
      'vless://$id@a.example.com:443?$tls&type=httpupgrade&path=/#a',
      'vmess://$vmess',
      'trojan://pw@a.example.com:443?$tls#a',
      'ss://${base64.encode(utf8.encode('aes-128-gcm:pw'))}@a.example.com:443#a',
      'hy2://pw@a.example.com:443?sni=example.com#a',
    ];
    const local = LocalProxy(socksPort: 10801, httpPort: 10802, user: 'u', pass: 'p');
    for (final link in links) {
      final node = LinkParser.parse(link);
      expect(node, isNotNull, reason: link);
      for (final config in [
        XrayConfig.build(node!, forTest: true),
        XrayConfig.build(node, local: local, fragment: true, joinConns: true),
      ]) {
        final file = File('${dir.path}/c.json')..writeAsStringSync(config);
        await run('${dir.path}/xray', ['run', '-test', '-c', file.path]);
      }
    }
    dir.deleteSync(recursive: true);
  }, skip: !Platform.isLinux, timeout: const Timeout(Duration(minutes: 5)));
}
