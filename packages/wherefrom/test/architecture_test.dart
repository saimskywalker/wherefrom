// The layers under lib/src, and what each may touch. See "Layout" in
// AGENTS.md.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// In order: a folder may import from itself and from folders listed before
/// it, never from one listed after it.
const _layers = ['model', 'platform', 'api'];

/// Everything `model/` may import besides its own files: values and rules
/// only, no channel, no I/O.
const _modelMayImport = {
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:math',
  'package:flutter/foundation.dart',
};

final _directive = RegExp(r"^(?:import|export)\s+'([^']+)'", multiLine: true);

Map<String, List<String>> _importsByFile() => {
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      file.path.replaceAll(r'\', '/').substring('lib/'.length): [
        for (final m in _directive.allMatches(file.readAsStringSync()))
          m.group(1)!,
      ],
};

/// `src/model/result.dart` -> `model`; anything else -> null.
String? _layerOf(String path) {
  final parts = path.split('/');
  return parts.length > 2 && parts.first == 'src' ? parts[1] : null;
}

String _resolve(String from, String uri) {
  final parts = from.split('/')..removeLast();
  for (final piece in uri.split('/')) {
    if (piece == '..') {
      parts.removeLast();
    } else if (piece != '.') {
      parts.add(piece);
    }
  }
  return parts.join('/');
}

void main() {
  final imports = _importsByFile();

  test('every folder under lib/src is a known layer', () {
    final folders = {
      for (final file in imports.keys)
        if (file.startsWith('src/')) _layerOf(file),
    };
    expect(folders.difference(_layers.toSet()), isEmpty);
  });

  test('layers only import from the layers below them', () {
    final violations = <String>[];
    imports.forEach((file, uris) {
      final from = _layerOf(file);
      if (from == null) return;
      for (final uri in uris) {
        if (uri.contains(':')) continue;
        final to = _layerOf(_resolve(file, uri));
        if (to != null && _layers.indexOf(to) > _layers.indexOf(from)) {
          violations.add('$file imports $uri');
        }
      }
    });
    expect(violations, isEmpty);
  });

  test('model/ imports no channel, Flutter UI or I/O', () {
    final violations = [
      for (final MapEntry(key: file, value: uris) in imports.entries)
        if (_layerOf(file) == 'model')
          for (final uri in uris)
            if (uri.contains(':') && !_modelMayImport.contains(uri))
              '$file: $uri',
    ];
    expect(violations, isEmpty);
  });

  test('only platform/ talks to the method channel', () {
    final channel = RegExp(r'\b(MethodChannel|BinaryMessenger)\b');
    final violations = [
      for (final file in imports.keys)
        if (_layerOf(file) != 'platform' &&
            (imports[file]!.contains('package:flutter/services.dart') ||
                channel.hasMatch(File('lib/$file').readAsStringSync())))
          file,
    ];
    expect(violations, isEmpty);
  });

  test('the Dart side reads no files and opens no connection', () {
    final network = RegExp(
      r'\b(HttpClient|Socket|RawSocket|WebSocket|HttpServer)\b',
    );
    final violations = [
      for (final MapEntry(key: file, value: uris) in imports.entries)
        if (uris.contains('dart:io') ||
            uris.any((u) => u.startsWith('package:http')) ||
            network.hasMatch(File('lib/$file').readAsStringSync()))
          file,
    ];
    expect(violations, isEmpty);
  });
}
