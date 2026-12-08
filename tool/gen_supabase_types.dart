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
      _applyMigrationOverlay(
        file.readAsStringSync(),
        tables,
        enums,
        sourceName: file.uri.pathSegments.last,
      );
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
  Map<String, List<String>> enums, {
  String sourceName = 'migration.sql',
}) {
  final cleaned = _stripSqlComments(sql);

  // 1. Enum values added by migrations.
  final addEnumValRegex = RegExp(
    r"ALTER\s+TYPE\s+(?:public\.)?([a-z_][a-z0-9_]*)\s+ADD\s+VALUE\s+(?:IF\s+NOT\s+EXISTS\s+)?'([^']+)'",
    caseSensitive: false,
  );
  for (final match in addEnumValRegex.allMatches(cleaned)) {
    final enumName = match.group(1)!.toLowerCase();
    final val = match.group(2)!;
    final list = enums[enumName];
    if (list != null && !list.contains(val)) {
      list.add(val);
    }
  }

  // 2. CREATE TABLE for public tables missing from the snapshot.
  //    Fail loudly if a public CREATE TABLE cannot be parsed into columns.
  final createTableRegex = RegExp(
    r'\bCREATE\s+(?:(TEMP|TEMPORARY|UNLOGGED)\s+)?TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?(?:([a-z_][a-z0-9_]*)\.)?"?([a-z_][a-z0-9_]*)"?\s*\(',
    caseSensitive: false,
  );
  for (final match in createTableRegex.allMatches(cleaned)) {
    final qualifier = match.group(1)?.toUpperCase();
    if (qualifier == 'TEMP' || qualifier == 'TEMPORARY') continue;
    final schema = match.group(2)?.toLowerCase();
    if (schema != null && schema != 'public') continue;
    final tableName = match.group(3)!.toLowerCase();
    if (tables.containsKey(tableName)) continue;

    final openParenIndex = match.end - 1;
    final body = _extractBalancedParens(cleaned, openParenIndex);
    if (body == null) {
      stderr.writeln(
        'Failed to parse CREATE TABLE public.$tableName in $sourceName: '
        'unbalanced parentheses.',
      );
      exit(1);
    }
    final parsedCols = <_ColumnSpec>[];
    for (final rawItem in _splitTopLevelCommas(body)) {
      final item = rawItem.trim();
      if (item.isEmpty) continue;
      if (_isTableConstraintClause(item)) continue;
      final col = _parseColumnDefinition(item, enums);
      if (col != null && !parsedCols.any((c) => c.name == col.name)) {
        parsedCols.add(col);
      }
    }
    if (parsedCols.isEmpty) {
      stderr.writeln(
        'Failed to parse columns for CREATE TABLE public.$tableName in '
        '$sourceName (missing from schema snapshot).',
      );
      exit(1);
    }
    tables[tableName] = parsedCols;
  }

  // 3. ALTER TABLE ... ADD COLUMN (every ADD COLUMN clause in each statement).
  final alterTableRegex = RegExp(
    r'\bALTER\s+TABLE\s+(?:IF\s+EXISTS\s+)?(?:ONLY\s+)?(?:([a-z_][a-z0-9_]*)\.)?"?([a-z_][a-z0-9_]*)"?\s+',
    caseSensitive: false,
  );
  final addColumnPrefixRegex = RegExp(
    r'^ADD\s+COLUMN\s+(?:IF\s+NOT\s+EXISTS\s+)?(.+)$',
    caseSensitive: false,
    dotAll: true,
  );
  for (final match in alterTableRegex.allMatches(cleaned)) {
    final schema = match.group(1)?.toLowerCase();
    if (schema != null && schema != 'public') continue;
    final tableName = match.group(2)!.toLowerCase();
    final cols = tables[tableName];
    if (cols == null) continue;

    final stmtBody = _extractUntilSemicolon(cleaned, match.end);
    for (final rawClause in _splitTopLevelCommas(stmtBody)) {
      final clause = rawClause.trim();
      if (clause.isEmpty) continue;
      final addMatch = addColumnPrefixRegex.firstMatch(clause);
      if (addMatch == null) continue;
      final col = _parseColumnDefinition(addMatch.group(1)!.trim(), enums);
      if (col == null) continue;
      if (!cols.any((c) => c.name == col.name)) {
        cols.add(col);
      }
    }
  }
}

String _stripSqlComments(String sql) {
  final out = StringBuffer();
  var i = 0;
  var inSingleQuote = false;
  while (i < sql.length) {
    final ch = sql[i];
    if (inSingleQuote) {
      out.write(ch);
      if (ch == "'") {
        if (i + 1 < sql.length && sql[i + 1] == "'") {
          out.write(sql[i + 1]);
          i += 2;
          continue;
        }
        inSingleQuote = false;
      }
      i++;
      continue;
    }
    if (ch == "'") {
      inSingleQuote = true;
      out.write(ch);
      i++;
      continue;
    }
    if (ch == '-' && i + 1 < sql.length && sql[i + 1] == '-') {
      i += 2;
      while (i < sql.length && sql[i] != '\n') {
        i++;
      }
      out.write(' ');
      continue;
    }
    if (ch == '/' && i + 1 < sql.length && sql[i + 1] == '*') {
      i += 2;
      while (i + 1 < sql.length && !(sql[i] == '*' && sql[i + 1] == '/')) {
        i++;
      }
      i = i + 2 <= sql.length ? i + 2 : sql.length;
      out.write(' ');
      continue;
    }
    out.write(ch);
    i++;
  }
  return out.toString();
}

String? _extractBalancedParens(String sql, int openParenIndex) {
  if (openParenIndex < 0 ||
      openParenIndex >= sql.length ||
      sql[openParenIndex] != '(') {
    return null;
  }
  var depth = 0;
  var inSingleQuote = false;
  for (var i = openParenIndex; i < sql.length; i++) {
    final ch = sql[i];
    if (inSingleQuote) {
      if (ch == "'") {
        if (i + 1 < sql.length && sql[i + 1] == "'") {
          i++;
        } else {
          inSingleQuote = false;
        }
      }
      continue;
    }
    if (ch == "'") {
      inSingleQuote = true;
    } else if (ch == '(') {
      depth++;
    } else if (ch == ')') {
      depth--;
      if (depth == 0) {
        return sql.substring(openParenIndex + 1, i);
      }
    }
  }
  return null;
}

String _extractUntilSemicolon(String sql, int startIndex) {
  var depth = 0;
  var inSingleQuote = false;
  for (var i = startIndex; i < sql.length; i++) {
    final ch = sql[i];
    if (inSingleQuote) {
      if (ch == "'") {
        if (i + 1 < sql.length && sql[i + 1] == "'") {
          i++;
        } else {
          inSingleQuote = false;
        }
      }
      continue;
    }
    if (ch == "'") {
      inSingleQuote = true;
    } else if (ch == '(') {
      depth++;
    } else if (ch == ')') {
      if (depth > 0) depth--;
    } else if (ch == ';' && depth == 0) {
      return sql.substring(startIndex, i);
    }
  }
  return sql.substring(startIndex);
}

List<String> _splitTopLevelCommas(String input) {
  final parts = <String>[];
  var depth = 0;
  var inSingleQuote = false;
  var start = 0;
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    if (inSingleQuote) {
      if (ch == "'") {
        if (i + 1 < input.length && input[i + 1] == "'") {
          i++;
        } else {
          inSingleQuote = false;
        }
      }
      continue;
    }
    if (ch == "'") {
      inSingleQuote = true;
    } else if (ch == '(') {
      depth++;
    } else if (ch == ')') {
      if (depth > 0) depth--;
    } else if (ch == ',' && depth == 0) {
      parts.add(input.substring(start, i));
      start = i + 1;
    }
  }
  parts.add(input.substring(start));
  return parts;
}

bool _isTableConstraintClause(String clause) {
  return RegExp(
    r'^(?:CONSTRAINT|PRIMARY\s+KEY|UNIQUE|CHECK|FOREIGN\s+KEY|EXCLUDE|LIKE)\b',
    caseSensitive: false,
  ).hasMatch(clause);
}

_ColumnSpec? _parseColumnDefinition(
  String def,
  Map<String, List<String>> enums,
) {
  final colMatch = RegExp(
    r'^"?([a-z_][a-z0-9_]*)"?\s+'
    r'('
    r'(?:(?:public\.)?(?:'
    r'timestamp(?:\s*\([^)]*\))?\s+(?:with|without)\s+time\s+zone'
    r'|time(?:\s*\([^)]*\))?\s+(?:with|without)\s+time\s+zone'
    r'|double\s+precision'
    r'|character\s+varying(?:\s*\([^)]*\))?'
    r'|bit\s+varying(?:\s*\([^)]*\))?'
    r'|[a-z_][a-z0-9_]*(?:\s*\([^)]*\))?'
    r'))'
    r'(?:\s*\[\s*\]|\s+ARRAY)*'
    r')'
    r'(.*)$',
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(def.trim());
  if (colMatch == null) return null;

  final colName = colMatch.group(1)!.toLowerCase();
  final rawType = colMatch
      .group(2)!
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase();
  final tail = colMatch.group(3)!.toUpperCase();
  final isNotNull =
      RegExp(r'\bNOT\s+NULL\b').hasMatch(tail) ||
      RegExp(r'\bPRIMARY\s+KEY\b').hasMatch(tail);
  final hasDefault = RegExp(r'\bDEFAULT\b').hasMatch(tail);

  return _ColumnSpec(
    name: colName,
    dataType: rawType,
    udtName: _sqlTypeToUdt(rawType, enums),
    isNullable: !isNotNull,
    hasDefault: hasDefault,
  );
}

String _sqlTypeToUdt(String rawType, Map<String, List<String>> enums) {
  var t = rawType.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
  if (t.startsWith('public.')) {
    t = t.substring('public.'.length);
  }

  var isArray = false;
  while (t.endsWith('[]') || t.endsWith(' array')) {
    isArray = true;
    if (t.endsWith('[]')) {
      t = t.substring(0, t.length - 2).trim();
    } else {
      t = t.substring(0, t.length - ' array'.length).trim();
    }
  }

  final base = t.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
  if (isArray) {
    if (base == 'uuid') return '_uuid';
    if (base == 'bigint' || base == 'int8') return '_int8';
    if (base == 'integer' ||
        base == 'int' ||
        base == 'int4' ||
        base == 'smallint' ||
        base == 'int2') {
      return '_int4';
    }
    return '_text';
  }

  if (enums.containsKey(base)) return base;
  if (base.startsWith('text') ||
      base.startsWith('varchar') ||
      base.startsWith('character') ||
      base == 'char') {
    return 'text';
  }
  if (base == 'uuid') return 'uuid';
  if (base == 'bool' || base == 'boolean') return 'bool';
  if (base == 'bigint' || base == 'int8' || base == 'bigserial') return 'int8';
  if (base == 'integer' ||
      base == 'int' ||
      base == 'int4' ||
      base == 'smallint' ||
      base == 'int2' ||
      base == 'serial') {
    return 'int4';
  }
  if (base == 'numeric' ||
      base == 'decimal' ||
      base == 'double precision' ||
      base == 'real' ||
      base == 'float4' ||
      base == 'float8') {
    return 'numeric';
  }
  if (base == 'timestamptz' || base == 'timestamp with time zone') {
    return 'timestamptz';
  }
  if (base == 'timestamp' || base == 'timestamp without time zone') {
    return 'timestamp';
  }
  if (base == 'date') return 'date';
  if (base == 'timetz' || base == 'time with time zone') return 'timetz';
  if (base == 'time' || base == 'time without time zone') return 'time';
  if (base == 'jsonb') return 'jsonb';
  if (base == 'json') return 'json';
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
