// The package is pure Dart for servers: no I/O, no network, no Flutter and
// no third-party code in lib/. CI separately checks `dart pub deps`.
import 'dart:io';

import 'package:test/test.dart';

final _directive = RegExp(r"^(?:import|export)\s+'([^']+)'", multiLine: true);

void main() {
  test('lib/ imports only dart:core libraries and its own files', () {
    const allowed = {'dart:async', 'dart:collection', 'dart:convert'};
    final violations = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final m in _directive.allMatches(file.readAsStringSync()))
            if (m.group(1)!.contains(':') && !allowed.contains(m.group(1)))
              '${file.path}: ${m.group(1)}',
    ];
    expect(violations, isEmpty);
  });
}
