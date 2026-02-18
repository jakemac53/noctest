import 'package:nocterm/nocterm.dart';
import '../models.dart';
import '../test_runner.dart';

class NoctermTestRunnerApp extends StatefulComponent {
  const NoctermTestRunnerApp({super.key});

  @override
  State<NoctermTestRunnerApp> createState() => _NoctermTestRunnerAppState();
}

class _NoctermTestRunnerAppState extends State<NoctermTestRunnerApp> {
  final TestRunner _runner = TestRunner();
  int _selectedIndex = 0;
  final List<TestNode> _flatNodes = [];

  @override
  void initState() {
    super.initState();
    _runner.onUpdate = () {
      _refreshFlatNodes();
    };
    _runner.runTests();
  }

  void _refreshFlatNodes() {
    setState(() {
      _flatNodes.clear();
      for (final suite in _runner.suites) {
        _addNodeToFlatList(suite);
      }
    });
  }

  void _addNodeToFlatList(TestNode node) {
    _flatNodes.add(node);
    if (node.isExpanded) {
      if (node is TestSuite) {
        for (final child in node.children) {
          _addNodeToFlatList(child);
        }
      } else if (node is TestGroup) {
        for (final child in node.children) {
          _addNodeToFlatList(child);
        }
      }
    }
  }

  @override
  Component build(BuildContext context) {
    return NoctermApp(
      title: 'Noctest Runner',
      child: Focusable(
        focused: true,
        onKeyEvent: (event) {
          if (event.logicalKey == LogicalKey.keyQ) {
            shutdownApp();
            return true;
          } else if (event.logicalKey == LogicalKey.arrowDown) {
            setState(() {
              _selectedIndex = (_selectedIndex + 1) % _flatNodes.length;
            });
            return true;
          } else if (event.logicalKey == LogicalKey.arrowUp) {
            setState(() {
              _selectedIndex =
                  (_selectedIndex - 1 + _flatNodes.length) % _flatNodes.length;
            });
            return true;
          } else if (event.logicalKey == LogicalKey.arrowLeft) {
            final node = _flatNodes[_selectedIndex];
            if (node.parent != null) {
              setState(() {
                _selectedIndex = _flatNodes.indexOf(node.parent!);
              });
            }
            return true;
          } else if (event.logicalKey == LogicalKey.arrowRight) {
            final node = _flatNodes[_selectedIndex];
            if ((node is TestSuite || node is TestGroup) && !node.isExpanded) {
              setState(() {
                node.isExpanded = true;
                _refreshFlatNodes();
              });
            } else {
              // Jump to first child if available
              if (_selectedIndex + 1 < _flatNodes.length) {
                final nextNode = _flatNodes[_selectedIndex + 1];
                if (nextNode.parent == node) {
                  setState(() {
                    _selectedIndex = _selectedIndex + 1;
                  });
                }
              }
            }
            return true;
          } else if (event.logicalKey == LogicalKey.space) {
            final node = _flatNodes[_selectedIndex];
            setState(() {
              node.isExpanded = !node.isExpanded;
              _refreshFlatNodes();
            });
            return true;
          } else if (event.logicalKey == LogicalKey.enter) {
            final node = _flatNodes[_selectedIndex];
            _runNode(node);
            return true;
          } else if (event.logicalKey == LogicalKey.keyR) {
            _runner.runTests();
            return true;
          } else if (event.logicalKey == LogicalKey.keyF) {
            _runFailingTests();
            return true;
          }
          return false;
        },
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _flatNodes.isEmpty
                  ? Center(child: Text('Scanning for tests...'))
                  : ListView.builder(
                      itemCount: _flatNodes.length,
                      itemBuilder: (context, index) {
                        return _buildNodeItem(
                          _flatNodes[index],
                          index == _selectedIndex,
                        );
                      },
                    ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Component _buildHeader() {
    final rootCounts = StatusCounts();
    for (final suite in _runner.suites) {
      rootCounts.add(suite.getCounts());
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: Color(0xFF1E1E1E),
        border: BoxBorder(bottom: BorderSide(color: Color(0xFF333333))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Text(
                ' Noctest Runner ',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              if (rootCounts.passed > 0) ...[
                SizedBox(width: 2),
                Text(
                  '✓ ${rootCounts.passed}',
                  style: TextStyle(color: Color(0xFF2ECC71)),
                ),
              ],
              if (rootCounts.failed > 0) ...[
                SizedBox(width: 1),
                Text(
                  '✗ ${rootCounts.failed}',
                  style: TextStyle(color: Color(0xFFE74C3C)),
                ),
              ],
              if (rootCounts.running > 0) ...[
                SizedBox(width: 1),
                Text(
                  '● ${rootCounts.running}',
                  style: TextStyle(color: Color(0xFF3498DB)),
                ),
              ],
              if (rootCounts.skipped > 0) ...[
                SizedBox(width: 1),
                Text(
                  '⚠ ${rootCounts.skipped}',
                  style: TextStyle(color: Color(0xFFF1C40F)),
                ),
              ],
            ],
          ),
          Text(
            ' [Space] Toggle  [Enter] Run  [R] Run All  [F] Run Failed  [Q] Quit ',
          ),
        ],
      ),
    );
  }

  Component _buildNodeItem(TestNode node, bool isSelected) {
    int depth = 0;
    TestNode? current = node.parent;
    while (current != null) {
      depth++;
      current = current.parent;
    }

    final prefix = '  ' * depth;
    final expansionIcon = (node is TestSuite || node is TestGroup)
        ? (node.isExpanded ? '▼ ' : '▶ ')
        : '  ';

    final List<Component> statusIndicators = [];

    if (node is TestCase) {
      Color statusColor;
      String statusIcon;
      switch (node.status) {
        case TestStatus.pending:
          statusColor = Color(0xFF888888);
          statusIcon = '○';
          break;
        case TestStatus.running:
          statusColor = Color(0xFF3498DB);
          statusIcon = '●';
          break;
        case TestStatus.passed:
          statusColor = Color(0xFF2ECC71);
          statusIcon = '✓';
          break;
        case TestStatus.failed:
          statusColor = Color(0xFFE74C3C);
          statusIcon = '✗';
          break;
        case TestStatus.skipped:
          statusColor = Color(0xFFF1C40F);
          statusIcon = '⚠';
          break;
      }
      statusIndicators.add(
        Text('$statusIcon ', style: TextStyle(color: statusColor)),
      );
    } else {
      final counts = node.getCounts();
      if (counts.isEmpty) {
        statusIndicators.add(
          Text('○ ', style: TextStyle(color: Color(0xFF888888))),
        );
      } else {
        if (counts.failed > 0) {
          statusIndicators.add(
            Text(
              '✗ ${counts.failed} ',
              style: TextStyle(color: Color(0xFFE74C3C)),
            ),
          );
        }
        if (counts.running > 0) {
          statusIndicators.add(
            Text(
              '● ${counts.running} ',
              style: TextStyle(color: Color(0xFF3498DB)),
            ),
          );
        }
        if (counts.passed > 0) {
          statusIndicators.add(
            Text(
              '✓ ${counts.passed} ',
              style: TextStyle(color: Color(0xFF2ECC71)),
            ),
          );
        }
        if (counts.skipped > 0) {
          statusIndicators.add(
            Text(
              '⚠ ${counts.skipped} ',
              style: TextStyle(color: Color(0xFFF1C40F)),
            ),
          );
        }
      }
    }

    return MouseRegion(
      onEnter: (event) {
        setState(() {
          _selectedIndex = _flatNodes.indexOf(node);
        });
      },
      child: Container(
        decoration: BoxDecoration(color: isSelected ? Color(0xFF333333) : null),
        child: Row(
          children: [
            GestureDetector(
              onTap: () {
                if (node is TestSuite || node is TestGroup) {
                  setState(() {
                    node.isExpanded = !node.isExpanded;
                    _refreshFlatNodes();
                  });
                }
              },
              child: Text('$prefix$expansionIcon'),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () => _runNode(node),
                child: Row(
                  children: [
                    ...statusIndicators,
                    Text(node.name),
                    if (node.errors.isNotEmpty)
                      Text(
                        ' (Failed)',
                        style: TextStyle(color: Color(0xFFE74C3C)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Component _buildFooter() {
    final node = _flatNodes.isEmpty ? null : _flatNodes[_selectedIndex];
    return Container(
      height: 5,
      decoration: BoxDecoration(
        border: BoxBorder(top: BorderSide(color: Color(0xFF333333))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (node != null && node.errors.isNotEmpty)
            ...node.errors
                .take(4)
                .map(
                  (e) => Text(
                    ' Error: $e',
                    style: TextStyle(color: Color(0xFFE74C3C)),
                  ),
                ),
          if (node != null && node.errors.isEmpty && node.messages.isNotEmpty)
            ...node.messages.take(4).map((m) => Text(' $m')),
        ],
      ),
    );
  }

  void _runNode(TestNode node) {
    if (node is TestSuite) {
      _runner.runTests(paths: [node.path]);
    } else {
      // Find path from suite
      TestNode? current = node;
      while (current is! TestSuite && current != null) {
        current = current.parent;
      }
      if (current is TestSuite) {
        _runner.runTests(
          paths: [current.path],
          nameRegex: RegExp.escape(node.fullName),
        );
      }
    }
  }

  void _runFailingTests() {
    final failingTests = <TestCase>[];
    final failingSuites = <String>{};

    void collect(TestNode node) {
      if (node is TestCase && node.status == TestStatus.failed) {
        failingTests.add(node);
        // Find suite path
        TestNode? current = node;
        while (current is! TestSuite && current != null) {
          current = current.parent;
        }
        if (current is TestSuite) {
          failingSuites.add(current.path);
        }
      }
      if (node is TestSuite) {
        for (final child in node.children) {
          collect(child);
        }
      } else if (node is TestGroup) {
        for (final child in node.children) {
          collect(child);
        }
      }
    }

    for (final suite in _runner.suites) {
      collect(suite);
    }

    if (failingTests.isEmpty) return;

    final regex = failingTests.map((t) => RegExp.escape(t.fullName)).join('|');
    _runner.runTests(paths: failingSuites.toList(), nameRegex: regex);
  }
}
