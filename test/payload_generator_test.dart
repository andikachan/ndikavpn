import 'package:flutter_test/flutter_test.dart';
import 'package:ndikavpn/core/services/payload_generator.dart';

void main() {
  test('generates valid HTTP/WS payload', () {
    final p = PayloadGenerator.generate(
      bugHost: 'cdn.example.com',
      injectionMode: 'websocket',
    );
    expect(p.contains('Upgrade: websocket'), isTrue);
    expect(PayloadGenerator.validate(p), isEmpty);
  });

  test('warns on empty or incomplete payload', () {
    expect(PayloadGenerator.validate(''), isNotEmpty);
    expect(PayloadGenerator.validate('GET / HTTP/1.1'), isNotEmpty);
  });
}
