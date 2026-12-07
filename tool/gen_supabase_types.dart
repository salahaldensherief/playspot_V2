import 'dart:convert';
import 'dart:io';

/// Zero-dependency Supabase Dart schema generator.
///
/// Usage:
///   dart run tool/gen_supabase_types.dart
///   dart run tool/gen_supabase_types.dart --check
///   dart run tool/gen_supabase_types.dart --check --output path/to/file.dart
void main(List<String> args) {
  final checkOnly = args.contains('--check');
  String snapshotPath = 'supabase/schema/public_schema_snapshot.json';
  String migrationsDirPath = 'supabase/migrations';
  String outputPath = 'lib/core/supabase/database_types.g.dart';

  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--snapshot' && i + 1 < args.length) {
      snapshotPath = args[++i];
    } else if (args[i] == '--migrations' && i + 1 < args.length) {
      migrationsDirPath = args[++i];
    } else if (args[i] == '--output' && i + 1 < args.length) {
      outputPath = args[++i];
    }
  }

  final snapshotFile = File(snapshotPath);
  if (!snapshotFile.existsSync()) {
    stderr.writeln('Schema snapshot not found: $snapshotPath');
    exit(2);
  }

  final raw =
      jsonDecode(snapshotFile.readAsStringSync()) as Map<String, dynamic>;
  final enums = <String, List<String>>{};
  for (final item in (raw['enums'] as List<dynamic>? ?? const [])) {
    final map = item as Map<String, dynamic>;
    final name = map['name'] as String;
    final values = (map['values'] as List<dynamic>).cast<String>().toList();
    enums[name] = values;
  }

  final tables = <String, List<_ColumnSpec>>{};
  for (final item in (raw['tables'] as List<dynamic>? ?? const [])) {
    final map = item as Map<String, dynamic>;
    final name = map['name'] as String;
    final cols = <_ColumnSpec>[];
    for (final col in (map['columns'] as List<dynamic>? ?? const [])) {
      final c = col as Map<String, dynamic>;
      cols.add(
        _ColumnSpec(
          name: c['name'] as String,
          dataType: c['data_type'] as String,
          udtName: c['udt_name'] as String,
          isNullable: c['is_nullable'] as bool? ?? true,
          hasDefault: c['has_default'] as bool? ?? false,
        ),
      );
    }
    tables[name] = cols;
  }

  // Apply additive column/enum changes from committed migrations so unapplied
  // migrations are reflected in generated types and caught by --check in CI.
  final migrationsDir = Directory(migrationsDirPath);
  if (migrationsDir.existsSync()) {
    final sqlFiles =
        migrationsDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.sql'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in sqlFiles) {
      _applyMigrationOverlay(file.readAsStringSync(), tables, enums);
    }
  }

  final generated = _formatDart(_renderDart(enums, tables));
  final outFile = File(outputPath);

  if (checkOnly) {
    if (!outFile.existsSync()) {
      stderr.writeln(
        'Generated Supabase types file is missing: $outputPath\n'
        'Run: dart run tool/gen_supabase_types.dart',
      );
      exit(1);
    }
    final existing = outFile.readAsStringSync().replaceAll('\r\n', '\n');
    final expected = generated.replaceAll('\r\n', '\n');
    if (existing != expected) {
      stderr.writeln(
        'Generated Supabase types file is stale: $outputPath\n'
        'Run: dart run tool/gen_supabase_types.dart',
      );
      exit(1);
    }
    stdout.writeln(
      'OK: $outputPath is up to date (${tables.length} tables, ${enums.length} enums).',
    );
    return;
  }

  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(generated);
  stdout.writeln(
    'Generated $outputPath (${tables.length} tables, ${enums.length} enums).',
  );
}

String _formatDart(String source) {
  final tempDir = Directory.systemTemp.createTempSync('playspot_gen_types_');
  try {
    final tempFile = File('${tempDir.path}${Platform.pathSeparator}out.dart');
    tempFile.writeAsStringSync(source);
    final result = Process.runSync(Platform.resolvedExecutable, [
      'format',
      '--output=write',
      tempFile.path,
    ]);
    if (result.exitCode != 0) {
      return source;
    }
    return tempFile.readAsStringSync();
  } finally {
    tempDir.deleteSync(recursive: true);
  }
}

void _applyMigrationOverlay(
  String sql,
  Map<String, List<_ColumnSpec>> tables,
  Map<String, List<String>> enums,
) {
  final addColRegex = RegExp(
    r'ALTER\s+TABLE\s+(?:IF\s+EXISTS\s+)?(?:public\.)?"?([a-z_][a-z0-9_]*)"?\s+'
    r'ADD\s+COLUMN\s+(?:IF\s+NOT\s+EXISTS\s+)?"?([a-z_][a-z0-9_]*)"?\s+'
    r'([a-zA-Z0-9_\s]+?)(?:\s+NOT\s+NULL|\s+DEFAULT|\s+CHECK|\s+REFERENCES|\s*,|\s*;)',
    caseSensitive: false,
  );
  for (final match in addColRegex.allMatches(sql)) {
    final tableName = match.group(1)!.toLowerCase();
    final colName = match.group(2)!.toLowerCase();
    final rawType = match.group(3)!.trim().toLowerCase();
    final cols = tables[tableName];
    if (cols == null) continue;
    if (cols.any((c) => c.name == colName)) continue;
    final fullMatch = match.group(0)!.toUpperCase();
    final isNotNull = fullMatch.contains('NOT NULL');
    final hasDefault = fullMatch.contains('DEFAULT');
    cols.add(
      _ColumnSpec(
        name: colName,
        dataType: rawType,
        udtName: _sqlTypeToUdt(rawType),
        isNullable: !isNotNull,
        hasDefault: hasDefault,
      ),
    );
  }

  final addEnumValRegex = RegExp(
    r"ALTER\s+TYPE\s+(?:public\.)?([a-z_][a-z0-9_]*)\s+ADD\s+VALUE\s+(?:IF\s+NOT\s+EXISTS\s+)?'([^']+)'",
    caseSensitive: false,
  );
  for (final match in addEnumValRegex.allMatches(sql)) {
    final enumName = match.group(1)!.toLowerCase();
    final val = match.group(2)!;
    final list = enums[enumName];
    if (list != null && !list.contains(val)) {
      list.add(val);
    }
  }
}

String _sqlTypeToUdt(String rawType) {
  final t = rawType.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.startsWith('text') ||
      t.startsWith('varchar') ||
      t.startsWith('character')) {
    return 'text';
  }
  if (t.startsWith('uuid')) return 'uuid';
  if (t.startsWith('bool')) return 'bool';
  if (t.startsWith('bigint') || t == 'int8') return 'int8';
  if (t.startsWith('integer') || t == 'int' || t == 'int4' || t == 'smallint') {
    return 'int4';
  }
  if (t.startsWith('numeric') ||
      t.startsWith('decimal') ||
      t.startsWith('double') ||
      t.startsWith('real') ||
      t == 'float8') {
    return 'numeric';
  }
  if (t.startsWith('timestamptz') || t.contains('with time zone')) {
    return 'timestamptz';
  }
  if (t.startsWith('timestamp')) return 'timestamp';
  if (t == 'date') return 'date';
  if (t.startsWith('time')) return 'time';
  if (t == 'jsonb') return 'jsonb';
  if (t == 'json') return 'json';
  return 'text';
}

class _ColumnSpec {
  final String name;
  final String dataType;
  final String udtName;
  final bool isNullable;
  final bool hasDefault;

  const _ColumnSpec({
    required this.name,
    required this.dataType,
    required this.udtName,
    required this.isNullable,
    required this.hasDefault,
  });
}

String _toPascal(String snake) {
  return snake
      .split(RegExp(r'[^a-zA-Z0-9]+'))
      .where((p) => p.isNotEmpty)
      .map((p) => p[0].toUpperCase() + p.substring(1).toLowerCase())
      .join();
}

String _toCamel(String snake) {
  final pascal = _toPascal(snake);
  if (pascal.isEmpty) return 'field';
  final camel = pascal[0].toLowerCase() + pascal.substring(1);
  const reserved = {
    'class',
    'enum',
    'default',
    'switch',
    'case',
    'break',
    'continue',
    'return',
    'is',
    'in',
    'as',
    'new',
    'this',
    'super',
    'final',
    'const',
    'var',
    'void',
    'null',
    'true',
    'false',
    'operator',
    'static',
    'for',
    'while',
    'do',
    'if',
    'else',
    'try',
    'catch',
    'finally',
    'throw',
    'rethrow',
    'with',
    'extends',
    'implements',
    'assert',
    'values',
  };
  return reserved.contains(camel) ? '${camel}Value' : camel;
}

String _enumTypeName(String pgEnum) => 'Db${_toPascal(pgEnum)}';

String _rowClassName(String tableName) => '${_toPascal(tableName)}Row';

_DartTypeInfo _dartTypeFor(_ColumnSpec col, Map<String, List<String>> enums) {
  final udt = col.udtName;
  final nullable = col.isNullable;

  if (enums.containsKey(udt)) {
    final eName = _enumTypeName(udt);
    return _DartTypeInfo(
      type: nullable ? '$eName?' : eName,
      fromJson: nullable
          ? '$eName.tryFromDbValue(json[\'${col.name}\'])'
          : '$eName.fromDbValue(json[\'${col.name}\'])',
      toJson: nullable
          ? '${_toCamel(col.name)}?.dbValue'
          : '${_toCamel(col.name)}.dbValue',
    );
  }

  switch (udt) {
    case 'bool':
      return _DartTypeInfo(
        type: nullable ? 'bool?' : 'bool',
        fromJson: nullable
            ? '_asNullableBool(json[\'${col.name}\'])'
            : '_asBool(json[\'${col.name}\'])',
        toJson: _toCamel(col.name),
      );
    case 'int2':
    case 'int4':
    case 'int8':
      return _DartTypeInfo(
        type: nullable ? 'int?' : 'int',
        fromJson: nullable
            ? '_asNullableInt(json[\'${col.name}\'])'
            : '_asInt(json[\'${col.name}\'])',
        toJson: _toCamel(col.name),
      );
    case 'float4':
    case 'float8':
    case 'numeric':
      return _DartTypeInfo(
        type: nullable ? 'double?' : 'double',
        fromJson: nullable
            ? '_asNullableDouble(json[\'${col.name}\'])'
            : '_asDouble(json[\'${col.name}\'])',
        toJson: _toCamel(col.name),
      );
    case 'timestamptz':
    case 'timestamp':
      return _DartTypeInfo(
        type: nullable ? 'DateTime?' : 'DateTime',
        fromJson: nullable
            ? '_asNullableDateTime(json[\'${col.name}\'])'
            : '_asDateTime(json[\'${col.name}\'])',
        toJson: nullable
            ? '${_toCamel(col.name)}?.toUtc().toIso8601String()'
            : '${_toCamel(col.name)}.toUtc().toIso8601String()',
      );
    case 'jsonb':
    case 'json':
      return _DartTypeInfo(
        type: 'Object?',
        fromJson: 'json[\'${col.name}\']',
        toJson: _toCamel(col.name),
      );
    case '_text':
    case '_varchar':
    case '_uuid':
      return _DartTypeInfo(
        type: nullable ? 'List<String>?' : 'List<String>',
        fromJson: nullable
            ? '_asNullableStringList(json[\'${col.name}\'])'
            : '_asStringList(json[\'${col.name}\'])',
        toJson: _toCamel(col.name),
      );
    case '_int4':
    case '_int8':
      return _DartTypeInfo(
        type: nullable ? 'List<int>?' : 'List<int>',
        fromJson: nullable
            ? '_asNullableIntList(json[\'${col.name}\'])'
            : '_asIntList(json[\'${col.name}\'])',
        toJson: _toCamel(col.name),
      );
    default:
      return _DartTypeInfo(
        type: nullable ? 'String?' : 'String',
        fromJson: nullable
            ? '_asNullableString(json[\'${col.name}\'])'
            : '_asString(json[\'${col.name}\'])',
        toJson: _toCamel(col.name),
      );
  }
}

class _DartTypeInfo {
  final String type;
  final String fromJson;
  final String toJson;

  const _DartTypeInfo({
    required this.type,
    required this.fromJson,
    required this.toJson,
  });
}

String _renderDart(
  Map<String, List<String>> enums,
  Map<String, List<_ColumnSpec>> tables,
) {
  final buf = StringBuffer();
  buf.writeln('// GENERATED CODE - DO NOT MODIFY BY HAND');
  buf.writeln('// Generated by tool/gen_supabase_types.dart');
  buf.writeln('// Regenerate: dart run tool/gen_supabase_types.dart');
  buf.writeln(
    '// ignore_for_file: constant_identifier_names, lines_longer_than_80_chars',
  );
  buf.writeln('');
  buf.writeln("import 'package:equatable/equatable.dart';");
  buf.writeln('');
  buf.writeln('/// Typed descriptor for a Supabase `public` table.');
  buf.writeln('class DatabaseTable<T> {');
  buf.writeln('  final String name;');
  buf.writeln('  final List<String> columns;');
  buf.writeln('  final T Function(Map<String, dynamic> json) fromJson;');
  buf.writeln('');
  buf.writeln('  const DatabaseTable({');
  buf.writeln('    required this.name,');
  buf.writeln('    required this.columns,');
  buf.writeln('    required this.fromJson,');
  buf.writeln('  });');
  buf.writeln('}');
  buf.writeln('');

  final sortedEnumNames = enums.keys.toList()..sort();
  for (final enumName in sortedEnumNames) {
    final values = enums[enumName]!;
    final dartEnum = _enumTypeName(enumName);
    buf.writeln('/// Postgres enum `public.$enumName`.');
    buf.writeln('enum $dartEnum {');
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      final member = _toCamel(v);
      final sep = i == values.length - 1 ? ';' : ',';
      buf.writeln("  $member('$v')$sep");
    }
    buf.writeln('');
    buf.writeln('  final String dbValue;');
    buf.writeln('  const $dartEnum(this.dbValue);');
    buf.writeln('');
    buf.writeln('  static $dartEnum? tryFromDbValue(Object? raw) {');
    buf.writeln('    final s = raw?.toString();');
    buf.writeln('    if (s == null) return null;');
    buf.writeln('    for (final v in values) {');
    buf.writeln('      if (v.dbValue == s) return v;');
    buf.writeln('    }');
    buf.writeln('    return null;');
    buf.writeln('  }');
    buf.writeln('');
    buf.writeln('  static $dartEnum fromDbValue(Object? raw) {');
    buf.writeln('    final parsed = tryFromDbValue(raw);');
    buf.writeln('    if (parsed != null) return parsed;');
    buf.writeln("    throw FormatException('Unknown $enumName value: \$raw');");
    buf.writeln('  }');
    buf.writeln('}');
    buf.writeln('');
  }

  final sortedTableNames = tables.keys.toList()..sort();
  buf.writeln('/// Root schema registry for all `public` Supabase tables.');
  buf.writeln('abstract final class Database {');
  for (final t in sortedTableNames) {
    final rowClass = _rowClassName(t);
    final prop = _toCamel(t);
    buf.writeln(
      '  static const DatabaseTable<$rowClass> $prop = DatabaseTable<$rowClass>(',
    );
    buf.writeln("    name: '$t',");
    buf.writeln('    columns: $rowClass.columns,');
    buf.writeln('    fromJson: $rowClass.fromJson,');
    buf.writeln('  );');
  }
  buf.writeln('');
  buf.writeln('  static const Map<String, List<String>> tableColumns = {');
  for (final t in sortedTableNames) {
    final rowClass = _rowClassName(t);
    buf.writeln("    '$t': $rowClass.columns,");
  }
  buf.writeln('  };');
  buf.writeln('}');
  buf.writeln('');

  for (final t in sortedTableNames) {
    final cols = tables[t]!;
    final rowClass = _rowClassName(t);
    buf.writeln('/// Typed row model for `public.$t`.');
    buf.writeln('class $rowClass extends Equatable {');
    buf.writeln("  static const String tableName = '$t';");
    buf.writeln('  static const List<String> columns = [');
    for (final c in cols) {
      buf.writeln("    '${c.name}',");
    }
    buf.writeln('  ];');
    buf.writeln('');

    final dartTypes = <String, _DartTypeInfo>{};
    for (final c in cols) {
      final dt = _dartTypeFor(c, enums);
      dartTypes[c.name] = dt;
      buf.writeln('  final ${dt.type} ${_toCamel(c.name)};');
    }
    buf.writeln('');
    buf.writeln('  const $rowClass({');
    for (final c in cols) {
      final dt = dartTypes[c.name]!;
      final req = dt.type.endsWith('?') ? '' : 'required ';
      buf.writeln('    ${req}this.${_toCamel(c.name)},');
    }
    buf.writeln('  });');
    buf.writeln('');
    buf.writeln('  factory $rowClass.fromJson(Map<String, dynamic> json) {');
    buf.writeln('    return $rowClass(');
    for (final c in cols) {
      final dt = dartTypes[c.name]!;
      buf.writeln('      ${_toCamel(c.name)}: ${dt.fromJson},');
    }
    buf.writeln('    );');
    buf.writeln('  }');
    buf.writeln('');
    buf.writeln('  Map<String, dynamic> toJson() => {');
    for (final c in cols) {
      final dt = dartTypes[c.name]!;
      buf.writeln("    '${c.name}': ${dt.toJson},");
    }
    buf.writeln('  };');
    buf.writeln('');
    buf.writeln('  @override');
    buf.writeln('  List<Object?> get props => [');
    for (final c in cols) {
      buf.writeln('    ${_toCamel(c.name)},');
    }
    buf.writeln('  ];');
    buf.writeln('}');
    buf.writeln('');
  }

  buf.writeln('// Safe runtime parsing helpers (zero unsafe `as` casts).');
  buf.writeln("String _asString(Object? v) => v == null ? '' : v.toString();");
  buf.writeln('String? _asNullableString(Object? v) => v?.toString();');
  buf.writeln(
    'bool _asBool(Object? v) => v is bool ? v : v?.toString().toLowerCase() == \'true\';',
  );
  buf.writeln(
    'bool? _asNullableBool(Object? v) => v == null ? null : _asBool(v);',
  );
  buf.writeln(
    'int _asInt(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse(v?.toString() ?? \'\') ?? 0);',
  );
  buf.writeln(
    'int? _asNullableInt(Object? v) => v == null ? null : (v is int ? v : (v is num ? v.toInt() : int.tryParse(v.toString())));',
  );
  buf.writeln(
    'double _asDouble(Object? v) => v is double ? v : (v is num ? v.toDouble() : double.tryParse(v?.toString() ?? \'\') ?? 0.0);',
  );
  buf.writeln(
    'double? _asNullableDouble(Object? v) => v == null ? null : (v is double ? v : (v is num ? v.toDouble() : double.tryParse(v.toString())));',
  );
  buf.writeln(
    'DateTime _asDateTime(Object? v) => _asNullableDateTime(v) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);',
  );
  buf.writeln('DateTime? _asNullableDateTime(Object? v) {');
  buf.writeln('  if (v == null) return null;');
  buf.writeln('  if (v is DateTime) return v;');
  buf.writeln('  return DateTime.tryParse(v.toString());');
  buf.writeln('}');
  buf.writeln(
    'List<String> _asStringList(Object? v) => v is List ? v.map((e) => e.toString()).toList() : const [];',
  );
  buf.writeln(
    'List<String>? _asNullableStringList(Object? v) => v == null ? null : _asStringList(v);',
  );
  buf.writeln(
    'List<int> _asIntList(Object? v) => v is List ? v.map(_asInt).toList() : const [];',
  );
  buf.writeln(
    'List<int>? _asNullableIntList(Object? v) => v == null ? null : _asIntList(v);',
  );

  return buf.toString();
}
