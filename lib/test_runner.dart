import 'dart:convert';
import 'dart:io';
import 'models.dart';
import 'wire_protocol.dart';

class TestRunner {
  // Maps run-specific IDs to nodes for the current run
  final Map<int, TestNode> _nodesById = {};
  
  // Persistent nodes keyed by stable key (fullName)
  final Map<String, TestNode> _persistentNodes = {};
  
  final List<TestSuite> suites = [];
  Process? _process;

  void Function()? onUpdate;

  Future<void> runTests({List<String>? paths, String? nameRegex}) async {
    await stop();

    // Prepare for new run: reset status of nodes that MIGHT run
    resetNodesForRun(paths: paths, nameRegex: nameRegex);
    _nodesById.clear();

    final args = ['test', '--reporter', 'json'];
    if (paths != null && paths.isNotEmpty) {
      args.addAll(paths);
    }
    if (nameRegex != null && nameRegex.isNotEmpty) {
      args.addAll(['-n', nameRegex]);
    }

    _process = await Process.start('dart', args);
    
    _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(handleEvent);

    await _process!.exitCode;
  }

  void resetNodesForRun({List<String>? paths, String? nameRegex}) {
    final regex = nameRegex != null ? RegExp(nameRegex) : null;
    for (final suite in suites) {
      final isPathMatch =
          paths == null || paths.isEmpty || paths.contains(suite.path);
      _resetRecursive(suite, regex: regex, isPathMatch: isPathMatch);
    }
    onUpdate?.call();
  }

  void _resetRecursive(
    TestNode node, {
    RegExp? regex,
    required bool isPathMatch,
  }) {
    bool isTargeted = false;
    if (isPathMatch) {
      if (regex == null) {
        isTargeted = true;
      } else {
        if (regex.hasMatch(node.fullName)) {
          isTargeted = true;
        }
      }
    }

    // Only reset and set to running if this node is targeted for this specific run
    if (isTargeted) {
      node.reset();
      node.status = TestStatus.running;
    }

    if (node is TestSuite) {
      for (final child in node.children) {
        _resetRecursive(child, regex: regex, isPathMatch: isPathMatch);
      }
    } else if (node is TestGroup) {
      for (final child in node.children) {
        _resetRecursive(child, regex: regex, isPathMatch: isPathMatch);
      }
    }
  }

  Future<void> stop() async {
    _process?.kill();
    _process = null;
  }

  void handleEvent(String line) {
    if (line.isEmpty) return;
    try {
      final event = TestEvent(jsonDecode(line) as Map<String, dynamic>);

      if (event.isSuite) {
        final suiteData = event.asSuite.suite;
        final key = 'suite:${suiteData.path}';

        TestSuite suite;
        if (_persistentNodes.containsKey(key)) {
          suite = _persistentNodes[key] as TestSuite;
          suite.id = suiteData.id;
        } else {
          suite = TestSuite(
            id: suiteData.id,
            name: suiteData.path,
            path: suiteData.path,
          );
          _persistentNodes[key] = suite;
          suites.add(suite);
        }
        suite.status = TestStatus.running; // Mark as loading/running
        _nodesById[suite.id] = suite;
      } else if (event.isGroup) {
        final groupData = event.asGroup.group;
        final parentId = groupData.parentID;
        final suiteId = groupData.suiteID;
        final parent = _nodesById[parentId ?? suiteId];
        
        final fullName = groupData.name;

        // Skip redundant root group that often duplicates the suite name
        if (parentId == null &&
            (fullName.isEmpty || fullName == (parent as TestSuite?)?.path)) {
          _nodesById[groupData.id] = parent!;
          return;
        }

        // Shorten name by removing parent prefix
        String displayName = fullName;
        if (parent != null &&
            parent.name.isNotEmpty &&
            fullName.startsWith(parent.name)) {
          displayName = fullName.substring(parent.name.length).trim();
        }
        if (displayName.isEmpty) displayName = fullName;

        final key = 'group:${parent?.key}:$fullName';

        TestGroup group;
        if (_persistentNodes.containsKey(key)) {
          group = _persistentNodes[key] as TestGroup;
          group.id = groupData.id;
          group.name = displayName;
        } else {
          group = TestGroup(
            id: groupData.id,
            name: displayName,
            fullName: fullName,
            parent: parent,
          );
          _persistentNodes[key] = group;
          if (parent is TestSuite) parent.children.add(group);
          if (parent is TestGroup) parent.children.add(group);
        }
        group.status = TestStatus.running; // Mark as loading/running
        _nodesById[group.id] = group;
      } else if (event.isTestStart) {
        final testData = event.asTestStart.test;
        final fullName = testData.name;

        // Hide loading tests
        if (fullName.startsWith('loading ')) {
          final suiteId = testData.suiteID;
          _nodesById[testData.id] = _nodesById[suiteId]!;
          return;
        }

        final groupIds = testData.groupIDs;
        final groupId = groupIds.lastOrNull;
        final suiteId = testData.suiteID;
        final parent = _nodesById[groupId ?? suiteId];

        // Reset parent status to pending once we have a child test
        // so that getCounts sums only the children
        if (parent != null && parent.status == TestStatus.running) {
          parent.status = TestStatus.pending;
        }

        // Shorten name by removing parent prefix
        String displayName = fullName;
        if (parent != null &&
            parent.name.isNotEmpty &&
            fullName.startsWith(parent.name)) {
          displayName = fullName.substring(parent.name.length).trim();
        }
        if (displayName.isEmpty) displayName = fullName;

        final key = 'test:${parent?.key}:$fullName';

        TestCase test;
        if (_persistentNodes.containsKey(key)) {
          test = _persistentNodes[key] as TestCase;
          test.id = testData.id;
          test.name = displayName;
        } else {
          test = TestCase(
            id: testData.id,
            name: displayName,
            fullName: fullName,
            parent: parent,
          );
          _persistentNodes[key] = test;
          if (parent is TestSuite) parent.children.add(test);
          if (parent is TestGroup) parent.children.add(test);
        }
        _nodesById[test.id] = test;
        
        final hidden = testData.metadata.hidden;
        if (!hidden) {
          test.status = TestStatus.running;
        }
        
      } else if (event.isError) {
        final errorEvent = event.asError;
        final node = _nodesById[errorEvent.testID];
        if (node != null) {
          node.errors.add(errorEvent.error);
          node.status = TestStatus.failed;
        }
      } else if (event.isTestDone) {
        final doneEvent = event.asTestDone;
        final node = _nodesById[doneEvent.testID];
        if (node != null) {
          final result = doneEvent.result;
          final skipped = doneEvent.skipped;

          if (skipped) {
            node.status = TestStatus.skipped;
          } else if (result == 'success') {
            if (node is TestCase) node.status = TestStatus.passed;
          } else if (result == 'failure' || result == 'error') {
            node.status = TestStatus.failed;
          }
        }
      } else if (event.isPrint) {
        final printEvent = event.asPrint;
        final node = _nodesById[printEvent.testID];
        if (node != null) {
          node.messages.add(printEvent.message);
        }
      } else if (event.isDone) {
        // Entire project done - we can reset all remaining 'running' statuses
        for (final suite in suites) {
          _resetRunningRecursive(suite);
        }
      }
      onUpdate?.call();
    } catch (e) {
      // Ignore parse errors
    }
  }

  void _resetRunningRecursive(TestNode node) {
    if (node.status == TestStatus.running) {
      node.status = TestStatus.pending;
    }
    if (node is TestSuite) {
      for (final child in node.children) {
        _resetRunningRecursive(child);
      }
    } else if (node is TestGroup) {
      for (final child in node.children) {
        _resetRunningRecursive(child);
      }
    }
  }
}
