import 'package:test/test.dart';

void main() {
  group('Slow Group', () {
    test('Slow test 1', () async {
      await Future.delayed(Duration(seconds: 2));
      expect(true, isTrue);
    });

    test('Slow test 2', () async {
      await Future.delayed(Duration(seconds: 2));
      expect(true, isTrue);
    });
  });

  test('Fast test', () {
    expect(1, 1);
  });
}
