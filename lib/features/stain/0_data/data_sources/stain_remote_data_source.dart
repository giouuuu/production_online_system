import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/features/stain/0_data/models/stain_item.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StainRemoteDataSource {
  const StainRemoteDataSource({required SupabaseClient supabaseClient})
    : _supabaseClient = supabaseClient;

  final SupabaseClient _supabaseClient;

  Future<List<StainItem>> fetchStainItems({required String warehouseId}) async {
    final dynamic response = await _invokeFirstSuccessfulRpc(
      'production_get_stain_items',
      candidateParams: <Map<String, dynamic>>[
        <String, dynamic>{'p_warehouse_id': warehouseId},
        <String, dynamic>{'p_warehouseId': warehouseId},
        <String, dynamic>{'warehouse_id': warehouseId},
      ],
    );

    final List<dynamic> rows = switch (response) {
      List<dynamic> list => list,
      Map<String, dynamic> map =>
        (map['records'] as List<dynamic>?) ??
            (map['items'] as List<dynamic>?) ??
            (map['data'] as List<dynamic>?) ??
            const <dynamic>[],
      _ => throw StateError(
        'Unexpected response from production_get_stain_items.',
      ),
    };

    return rows
        .cast<Map<String, dynamic>>()
        .map(StainItem.fromMap)
        .toList(growable: false);
  }

  Future<dynamic> _invokeFirstSuccessfulRpc(
    String functionName, {
    required List<Map<String, dynamic>> candidateParams,
  }) async {
    Object? lastError;

    for (final Map<String, dynamic> params in candidateParams) {
      try {
        debugPrint('[StainRemoteDataSource] RPC call: $functionName $params');
        return await _supabaseClient.rpc(functionName, params: params);
      } catch (error) {
        lastError = error;
        debugPrint(
          '[StainRemoteDataSource] RPC failure: $functionName $params $error',
        );
      }
    }

    throw StateError(
      'Unable to call $functionName with the supported parameter shapes.'
      '${lastError == null ? '' : ' Last error: $lastError'}',
    );
  }
}
