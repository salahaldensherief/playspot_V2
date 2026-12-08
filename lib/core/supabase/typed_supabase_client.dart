import 'package:supabase_flutter/supabase_flutter.dart';
import 'database_types.g.dart';

/// Typed table query facade over [SupabaseClient] backed by generated
/// [DatabaseTable] descriptors from `database_types.g.dart`.
///
/// Since `supabase-dart` does not expose a generic `SupabaseClient<Database>`,
/// [TypedSupabaseClient] provides compile-time table names, column lists, and
/// safe typed row decoding without raw `Map<String, dynamic>` casts at call
/// sites.
class TypedSupabaseClient {
  final SupabaseClient raw;

  const TypedSupabaseClient(this.raw);

  /// Returns a typed table accessor for [table] (e.g. `Database.bookings`).
  TypedTableClient<T> table<T>(DatabaseTable<T> table) =>
      TypedTableClient<T>(raw, table);

  /// Executes a Postgres RPC through the underlying client.
  PostgrestFilterBuilder<T> rpc<T>(
    String fn, {
    Map<String, dynamic>? params,
    bool get = false,
  }) => raw.rpc<T>(fn, params: params, get: get);

  GoTrueClient get auth => raw.auth;
  SupabaseStorageClient get storage => raw.storage;
  RealtimeClient get realtime => raw.realtime;
}

/// Typed operations scoped to a single [DatabaseTable].
class TypedTableClient<T> {
  final SupabaseClient _client;
  final DatabaseTable<T> table;

  const TypedTableClient(this._client, this.table);

  /// Low-level query builder scoped to [table.name].
  SupabaseQueryBuilder get query => _client.from(table.name);

  /// Decodes a single raw JSON map into a typed [T] row.
  T decodeRow(Map<String, dynamic> row) => table.fromJson(row);

  /// Decodes a list of raw JSON maps into typed [T] rows.
  List<T> decodeRows(List<dynamic> rows) => rows
      .whereType<Map<Object?, Object?>>()
      .map((row) => table.fromJson(Map<String, dynamic>.from(row)))
      .toList();

  /// Fetches typed rows, optionally transforming the filter builder.
  Future<List<T>> selectRows({
    String columns = '*',
    PostgrestTransformBuilder<PostgrestList> Function(
      PostgrestFilterBuilder<PostgrestList> query,
    )?
    build,
  }) async {
    final base = _client.from(table.name).select(columns);
    final result = build != null ? await build(base) : await base;
    return decodeRows(result);
  }

  /// Fetches a single typed row or `null` if none matched.
  Future<T?> selectMaybeSingle({
    String columns = '*',
    required PostgrestFilterBuilder<PostgrestList> Function(
      PostgrestFilterBuilder<PostgrestList> query,
    )
    filter,
  }) async {
    final row = await filter(
      _client.from(table.name).select(columns),
    ).maybeSingle();
    if (row == null) return null;
    return decodeRow(Map<String, dynamic>.from(row));
  }

  /// Fetches a single typed row by `id` (or `null` if not found).
  Future<T?> selectById(String id, {String columns = '*'}) {
    return selectMaybeSingle(columns: columns, filter: (q) => q.eq('id', id));
  }
}
