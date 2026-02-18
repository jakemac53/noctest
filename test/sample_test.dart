import 'package:test/test.dart';

void main() {
  group('Success Group', () {
    test('Successful test', () {
      expect(1, 1);
    });

    test('Another successful test', () {
      print('Hello from a test!');
      expect(true, isTrue);
    });
  });

  group('Failure Group', () {
    test('Failing test', () {
      expect(1, 2);
    });

    test('Error test', () {
      throw Exception('Something went wrong!');
    });
  });

  group('Nested Group', () {
    group('Deep Group', () {
      test('Deep test', () {
        expect(42, 42);
      });
    });
  });

  test('Skipped test', () {
    expect(1, 1);
  }, skip: 'Not implemented yet');

  test('randomply failing or passing test', () {
    if (DateTime.now().second % 2 == 0) {
      expect(1, 1);
    } else {
      expect(1, 2);
    }
  });
}
