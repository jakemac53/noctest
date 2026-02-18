import 'dart:convert';
import 'dart:io';
import 'models.dart';

class TestRunner {
  final Map<int, TestNode> _nodes = {};
  final List<TestSuite> suites = [];
  Process? _process;

  void Function()? onUpdate;

  Future<void> runTests({String? path, String? nameFilter, bool onlyFailing = false}) async {
    await stop();

    final args = ['test', '--reporter', 'json'];
    if (path != null) args.add(path);
    if (nameFilter != null) {
      args.addAll(['--plain-name', nameFilter]);
    }
    // Note: 'onlyFailing' would require tracking previous failures, we can add that later if needed.

    _process = await Process.start('dart', args);
    
    _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_handleEvent);

    await _process!.exitCode;
  }

  Future<void> stop() async {
    _process?.kill();
    _process = null;
  }

  void _handleEvent(String line) {
    if (line.isEmpty) return;
    try {
      final event = jsonDecode(line) as Map<String, dynamic>;
      final type = event['type'] as String;

      switch (type) {
        case 'suite':
          final suite = TestSuite(
            id: event['suite']['id'] as int,
            name: event['suite']['path'] as String,
            path: event['suite']['path'] as String,
          );
          _nodes[suite.id] = suite;
          suites.add(suite);
          break;
        case 'group':
          final groupData = event['group'] as Map<String, dynamic>;
          final parentId = groupData['parentID'] as int?;
          final group = TestGroup(
            id: groupData['id'] as int,
            name: groupData['name'] as String,
            parent: parentId != null ? _nodes[parentId] : _nodes[groupData['suiteID']],
          );
          _nodes[group.id] = group;
          final parent = _nodes[parentId ?? groupData['suiteID']];
          if (parent is TestSuite) parent.children.add(group);
          if (parent is TestGroup) parent.children.add(group);
          break;
        case 'testStart':
          final testData = event['test'] as Map<String, dynamic>;
          final groupId = (testData['groupIDs'] as List).cast<int>().lastOrNull;
          final suiteId = testData['suiteID'] as int;
          final test = TestCase(
            id: testData['id'] as int,
            name: testData['name'] as String,
            parent: groupId != null ? _nodes[groupId] : _nodes[suiteId],
          );
          _nodes[test.id] = test;
          final parent = _nodes[groupId ?? suiteId];
          if (parent is TestSuite) parent.children.add(test);
          if (parent is TestGroup) parent.children.add(test);
          test.status = TestStatus.running;
          break;
        case 'error':
          final testId = event['testID'] as int;
          final node = _nodes[testId];
          if (node != null) {
            node.errors.add(event['error'] as String);
            node.status = TestStatus.failed;
          }
          break;
        case 'testDone':
          final testId = event['testID'] as int;
          final node = _nodes[testId];
          if (node != null) {
            final result = event['result'] as String;
            final hidden = event['hidden'] as bool;
            if (hidden) {
               // Ignore hidden tests for now as they are often just metadata
               break;
            }
            if (result == 'success') {
              node.status = TestStatus.passed;
            } else if (result == 'failure') {
              node.status = TestStatus.failed;
            } else if (result == 'error') {
              node.status = TestStatus.failed;
            }
          }
          break;
        case 'print':
          final testId = event['testID'] as int;
          final node = _nodes[testId];
          if (node != null) {
            node.messages.add(event['message'] as String);
          }
          break;
        case 'done':
          // Entire test run finished
          break;
      }
      onUpdate?.call();
    } catch (e) {
      // Ignore parse errors from non-json lines
    }
  }
}
