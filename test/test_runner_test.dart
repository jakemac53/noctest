import 'dart:convert';
import 'package:test/test.dart';
import 'package:nocterm_test/models.dart';
import 'package:nocterm_test/test_runner.dart';

void main() {
  late TestRunner runner;

  setUp(() {
    runner = TestRunner();
  });

  group('TestRunner Tree Construction', () {
    test('constructs basic tree from events', () {
      runner.handleEvent(
        jsonEncode({
          'type': 'suite',
          'suite': {'id': 0, 'path': 'test.dart'},
        }),
      );
      runner.handleEvent(
        jsonEncode({
          'type': 'testStart',
          'test': {'id': 1, 'name': 'test 1', 'suiteID': 0, 'groupIDs': []},
        }),
      );

      expect(runner.suites, hasLength(1));
      expect(runner.suites[0].children, hasLength(1));
      expect(runner.suites[0].children[0].name, 'test 1');
      expect(runner.suites[0].children[0].fullName, 'test 1');
    });

    test('skips redundant root group', () {
      runner.handleEvent(
        jsonEncode({
          'type': 'suite',
          'suite': {'id': 0, 'path': 'test.dart'},
        }),
      );
      // Redundant root group (name matches suite path)
      runner.handleEvent(
        jsonEncode({
          'type': 'group',
          'group': {
            'id': 1,
            'suiteID': 0,
            'parentID': null,
            'name': 'test.dart',
          },
        }),
      );
      runner.handleEvent(
        jsonEncode({
          'type': 'testStart',
          'test': {
            'id': 2,
            'name': 'test.dart test 1',
            'suiteID': 0,
            'groupIDs': [1],
          },
        }),
      );

      expect(runner.suites[0].children, hasLength(1));
      expect(runner.suites[0].children[0], isA<TestCase>());
      expect(runner.suites[0].children[0].name, 'test 1'); // Name shortened
    });

    test('shortens test names by removing parent prefix', () {
      runner.handleEvent(
        jsonEncode({
          'type': 'suite',
          'suite': {'id': 0, 'path': 'test.dart'},
        }),
      );
      runner.handleEvent(
        jsonEncode({
          'type': 'group',
          'group': {'id': 1, 'suiteID': 0, 'parentID': null, 'name': 'Group A'},
        }),
      );
      runner.handleEvent(
        jsonEncode({
          'type': 'testStart',
          'test': {
            'id': 2,
            'name': 'Group A Test 1',
            'suiteID': 0,
            'groupIDs': [1],
          },
        }),
      );

      final group = runner.suites[0].children[0] as TestGroup;
      expect(group.name, 'Group A');
      expect(group.children[0].name, 'Test 1');
      expect(group.children[0].fullName, 'Group A Test 1');
    });

    test('hides "loading" tests', () {
      runner.handleEvent(
        jsonEncode({
          'type': 'suite',
          'suite': {'id': 0, 'path': 'test.dart'},
        }),
      );
      runner.handleEvent(
        jsonEncode({
          'type': 'testStart',
          'test': {
            'id': 1,
            'name': 'loading test.dart',
            'suiteID': 0,
            'groupIDs': [],
          },
        }),
      );

      expect(runner.suites[0].children, isEmpty);
    });
  });

  group('TestRunner Status Management', () {
    test(
      'containers show running during loading but pending once children exist',
      () {
        runner.handleEvent(
          jsonEncode({
            'type': 'suite',
            'suite': {'id': 0, 'path': 'test.dart'},
          }),
        );
        expect(runner.suites[0].status, TestStatus.running);

        runner.handleEvent(
          jsonEncode({
            'type': 'testStart',
            'test': {'id': 1, 'name': 'test 1', 'suiteID': 0, 'groupIDs': []},
          }),
        );
        expect(runner.suites[0].status, TestStatus.pending);
        expect(runner.suites[0].children[0].status, TestStatus.running);
      },
    );

    test('done event clears remaining running statuses', () {
      runner.handleEvent(
        jsonEncode({
          'type': 'suite',
          'suite': {'id': 0, 'path': 'test.dart'},
        }),
      );
      expect(runner.suites[0].status, TestStatus.running);

      runner.handleEvent(jsonEncode({'type': 'done'}));
      expect(runner.suites[0].status, TestStatus.pending);
    });

    test('selective reset only affects targeted nodes', () async {
      // 1. Setup a state with two tests
      runner.handleEvent(
        jsonEncode({
          'type': 'suite',
          'suite': {'id': 0, 'path': 'test.dart'},
        }),
      );
      runner.handleEvent(
        jsonEncode({
          'type': 'testStart',
          'test': {'id': 1, 'name': 'test A', 'suiteID': 0, 'groupIDs': []},
        }),
      );
      runner.handleEvent(
        jsonEncode({'type': 'testDone', 'testID': 1, 'result': 'success'}),
      );
      runner.handleEvent(
        jsonEncode({
          'type': 'testStart',
          'test': {'id': 2, 'name': 'test B', 'suiteID': 0, 'groupIDs': []},
        }),
      );
      runner.handleEvent(
        jsonEncode({'type': 'testDone', 'testID': 2, 'result': 'failure'}),
      );

      expect(runner.suites[0].children[0].status, TestStatus.passed); // A
      expect(runner.suites[0].children[1].status, TestStatus.failed); // B

      // 2. Trigger a rerun of ONLY "test A"
      runner.resetNodesForRun(nameRegex: 'test A');

      expect(
        runner.suites[0].children[0].status,
        TestStatus.running,
      ); // A reset to running
      expect(
        runner.suites[0].children[1].status,
        TestStatus.failed,
      ); // B preserved
    });
  });
}
