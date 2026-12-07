import 'dart:io';

/// Enforces minimum line-coverage floors from an `lcov.info` report for
/// critical scopes (currently `lib/features/checkout/`).
///
/// Usage:
///   dart run tool/check_coverage_floor.dart [path/to/lcov.info]
class CoverageScopeFloor {
  const CoverageScopeFloor({required this.prefix, required this.minPercent});

  final String prefix;
  final double minPercent;
}

class CoverageSummary {
  const CoverageSummary({required this.linesHit, required this.linesFound});

  final int linesHit;
  final int linesFound;

  double get percent => linesFound == 0 ? 0.0 : (linesHit * 100.0) / linesFound;
}

const List<CoverageScopeFloor> defaultCoverageFloors = <CoverageScopeFloor>[
  CoverageScopeFloor(prefix: 'lib/features/checkout/', minPercent: 48.0),
];

CoverageSummary computeScopeCoverage(String lcovContent, String prefix) {
  final normalizedPrefix = prefix.replaceAll('\\', '/');
  var currentFile = '';
  var linesHit = 0;
  var linesFound = 0;

  for (final rawLine in lcovContent.split('\n')) {
    final line = rawLine.trim();
    if (line.startsWith('SF:')) {
      currentFile = line.substring(3).replaceAll('\\', '/');
      continue;
    }
    if (line == 'end_of_record') {
      currentFile = '';
      continue;
    }
    final matchesScope =
        currentFile == normalizedPrefix ||
        currentFile.startsWith(normalizedPrefix) ||
        currentFile.contains('/$normalizedPrefix');
    if (!matchesScope) continue;

    if (line.startsWith('LH:')) {
      linesHit += int.tryParse(line.substring(3)) ?? 0;
    } else if (line.startsWith('LF:')) {
      linesFound += int.tryParse(line.substring(3)) ?? 0;
    }
  }

  return CoverageSummary(linesHit: linesHit, linesFound: linesFound);
}

void main(List<String> args) {
  final lcovPath = args.isNotEmpty ? args.first : 'coverage/lcov.info';
  final file = File(lcovPath);
  if (!file.existsSync()) {
    stderr.writeln('Coverage file not found: $lcovPath');
    exitCode = 1;
    return;
  }

  final content = file.readAsStringSync();
  var failed = false;

  for (final floor in defaultCoverageFloors) {
    final summary = computeScopeCoverage(content, floor.prefix);
    final pct = summary.percent.toStringAsFixed(2);
    final minPct = floor.minPercent.toStringAsFixed(2);
    if (summary.linesFound == 0) {
      stderr.writeln(
        'FAIL ${floor.prefix}: 0 instrumented lines found in $lcovPath '
        '(required >= $minPct%)',
      );
      failed = true;
      continue;
    }
    if (summary.percent < floor.minPercent) {
      stderr.writeln(
        'FAIL ${floor.prefix}: $pct% (${summary.linesHit}/${summary.linesFound}) '
        'is below floor $minPct%',
      );
      failed = true;
    } else {
      stdout.writeln(
        'PASS ${floor.prefix}: $pct% (${summary.linesHit}/${summary.linesFound}) '
        '>= floor $minPct%',
      );
    }
  }

  if (failed) {
    exitCode = 1;
  }
}
