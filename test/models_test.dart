import 'package:test/test.dart';
import 'package:nocterm_test/models.dart';

void main() {
  group('StatusCounts', () {
    test('isEmpty returns true when all counts are zero', () {
      final counts = StatusCounts();
      expect(counts.isEmpty, isTrue);
    });

    test('isEmpty returns false when any count is non-zero', () {
      expect((StatusCounts()..passed = 1).isEmpty, isFalse);
      expect((StatusCounts()..failed = 1).isEmpty, isFalse);
      expect((StatusCounts()..running = 1).isEmpty, isFalse);
      expect((StatusCounts()..skipped = 1).isEmpty, isFalse);
    });

    test('add method sums counts correctly', () {
      final c1 = StatusCounts()
        ..passed = 1
        ..failed = 2
        ..running = 3
        ..skipped = 4;
      final c2 = StatusCounts()
        ..passed = 10
        ..failed = 20
        ..running = 30
        ..skipped = 40;

      c1.add(c2);

      expect(c1.passed, 11);
      expect(c1.failed, 22);
      expect(c1.running, 33);
      expect(c1.skipped, 44);
    });
  });

  group('TestNode Aggregation', () {
    test('TestCase returns own status in getCounts', () {
      final test = TestCase(id: 1, name: 'test', fullName: 'test');
      test.status = TestStatus.passed;
      expect(test.getCounts().passed, 1);

      test.status = TestStatus.failed;
      expect(test.getCounts().failed, 1);
    });

    test('TestSuite aggregates counts from direct children', () {
      final suite = TestSuite(id: 1, name: 'test.dart', path: 'test.dart');
      final t1 = TestCase(id: 2, name: 't1', fullName: 't1')
        ..status = TestStatus.passed;
      final t2 = TestCase(id: 3, name: 't2', fullName: 't2')
        ..status = TestStatus.failed;
      suite.children.addAll([t1, t2]);

      final counts = suite.getCounts();
      expect(counts.passed, 1);
      expect(counts.failed, 1);
    });

    test('TestGroup aggregates counts from nested children', () {
      final group = TestGroup(id: 1, name: 'group', fullName: 'group');
      final subGroup = TestGroup(id: 2, name: 'sub', fullName: 'group sub');
      final t1 = TestCase(id: 3, name: 't1', fullName: 'group t1')
        ..status = TestStatus.passed;
      final t2 = TestCase(id: 4, name: 't2', fullName: 'group sub t2')
        ..status = TestStatus.failed;

      group.children.add(t1);
      group.children.add(subGroup);
      subGroup.children.add(t2);

      final counts = group.getCounts();
      expect(counts.passed, 1);
      expect(counts.failed, 1);
    });

    test('Suite/Group returns own status when empty (loading phase)', () {
      final suite = TestSuite(id: 1, name: 'test.dart', path: 'test.dart');
      suite.status = TestStatus.running;
      expect(suite.getCounts().running, 1);

      final group = TestGroup(id: 2, name: 'group', fullName: 'group');
      group.status = TestStatus.running;
      expect(group.getCounts().running, 1);
    });
  });
}
