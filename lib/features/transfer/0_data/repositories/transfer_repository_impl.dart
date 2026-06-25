import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/features/transfer/0_data/data_sources/transfer_local_data_source.dart';
import 'package:production_inventory_system/features/transfer/0_data/data_sources/transfer_remote_data_source.dart';
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/repositories/transfer_repository.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class TransferRepositoryImpl implements TransferRepository {
  const TransferRepositoryImpl({
    required TransferLocalDataSource localDataSource,
    required TransferRemoteDataSource remoteDataSource,
    required WarehouseRemoteDataSource warehouseRemoteDataSource,
    required AppSessionController sessionController,
  }) : _localDataSource = localDataSource,
       _remoteDataSource = remoteDataSource,
       _sessionController = sessionController;

  final TransferLocalDataSource _localDataSource;
  final TransferRemoteDataSource _remoteDataSource;
  final AppSessionController _sessionController;

  @override
  Future<void> approveTransfer({
    required String transferId,
    required Map<String, int> approvedByItemId,
  }) async {
    final String accountId = _sessionController.activeAccountId ?? '';
    final String actorName = _actorName;
    return _localDataSource.approveTransferOffline(
      accountId: accountId,
      actorName: actorName,
      transferId: transferId,
      approvedByItemId: approvedByItemId,
    );
  }

  @override
  Future<void> deleteTransfer({required String transferId}) async {
    await _localDataSource.deleteTransferCache(transferId: transferId);
  }

  @override
  Future<TransferRequestDetailSnapshot> fetchTransferDetail({
    required String transferId,
  }) async {
    return _localDataSource.fetchTransferDetail(
      accountId: _sessionController.activeAccountId,
      transferId: transferId,
    );
  }

  @override
  Future<TransferRequestListSnapshot> fetchTransfers({
    required String warehouseId,
    String? status,
    String? search,
    String? fromWarehouseId,
    String? toWarehouseId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final String accountId = _sessionController.activeAccountId ?? '';
    return _localDataSource.fetchTransfers(
      accountId: accountId,
      warehouseId: warehouseId,
      status: status,
      search: search,
      fromWarehouseId: fromWarehouseId,
      toWarehouseId: toWarehouseId,
      dateFrom: dateFrom,
      dateTo: dateTo,
    );
  }

  @override
  Future<List<WarehouseSummary>> fetchWarehouses() async {
    return _localDataSource.fetchCachedWarehouses(
      accountId: _sessionController.activeAccountId,
      selectedWarehouse: _sessionController.selectedWarehouse,
    );
  }

  @override
  Future<List<TransferSourceItem>> fetchTransferSourceItems({
    required String warehouseId,
    String? search,
  }) {
    return _localDataSource.fetchTransferSourceItems(
      accountId: _sessionController.activeAccountId ?? '',
      warehouseId: warehouseId,
      search: search,
    );
  }

  @override
  Future<String> saveTransfer({
    required String fromWarehouseId,
    required String toWarehouseId,
    required String? transferId,
    required String? notes,
    required List<TransferRequestItem> items,
  }) async {
    final String accountId = _sessionController.activeAccountId ?? '';
    final String actorUserId = _sessionController.userProfile?.id ?? '';
    final String actorName = _actorName;
    return _localDataSource.saveTransferOffline(
      accountId: accountId,
      actorUserId: actorUserId,
      actorName: actorName,
      fromWarehouseId: fromWarehouseId,
      toWarehouseId: toWarehouseId,
      transferId: transferId,
      notes: notes,
      items: items,
    );
  }

  @override
  Future<void> transitionTransfer({
    required String transferId,
    required String toStatus,
    String? cancellationNote,
  }) async {
    final String accountId = _sessionController.activeAccountId ?? '';
    return _localDataSource.transitionTransferOffline(
      accountId: accountId,
      actorName: _actorName,
      transferId: transferId,
      toStatus: toStatus,
      cancellationNote: cancellationNote,
    );
  }

  @override
  Future<InventoryTransferMovementSnapshot> fetchTransferMovements({
    required String warehouseId,
    String? movementType,
  }) async {
    final String accountId = _sessionController.activeAccountId ?? '';
    return _localDataSource.fetchTransferMovements(
      accountId: accountId,
      warehouseId: warehouseId,
      movementType: movementType,
    );
  }

  @override
  Future<TransferSyncResult> syncPendingTransferActions({
    required String accountId,
    required String warehouseId,
  }) async {
    final List<TransferSyncQueueEntry> queue = await _localDataSource
        .loadPendingSyncQueue(warehouseId: warehouseId);
    int syncedCount = 0;
    int failedCount = 0;
    for (final TransferSyncQueueEntry entry in queue) {
      try {
        await _localDataSource.markSyncQueueEntrySyncing(entry.opId);
        await _syncQueueEntry(entry);
        await _localDataSource.markSyncQueueEntrySynced(entry.opId);
        syncedCount += 1;
      } catch (error, stackTrace) {
        debugPrint(
          '[TransferRepositoryImpl] sync failed opId=${entry.opId} '
          'action=${entry.action.value} error=$error\n$stackTrace',
        );
        await _localDataSource.markSyncQueueEntryFailed(entry.opId, '$error');
        await _localDataSource.markTransferSyncError(
          transferId: entry.transferLocalId,
          errorMessage: '$error',
        );
        failedCount += 1;
      }
    }
    return TransferSyncResult(
      processedCount: queue.length,
      syncedCount: syncedCount,
      failedCount: failedCount,
    );
  }

  @override
  Future<int> countPendingTransferActions({required String warehouseId}) {
    return _localDataSource.countPendingSyncQueue(warehouseId: warehouseId);
  }

  String get _actorName {
    final String displayName =
        _sessionController.userProfile?.displayName ?? '';
    if (displayName.isNotEmpty && displayName != 'Complete profile') {
      return displayName;
    }
    return _sessionController.userProfile?.email ?? 'Unknown user';
  }

  Future<void> _syncQueueEntry(TransferSyncQueueEntry entry) async {
    final Map<String, dynamic> payload =
        jsonDecode(entry.payloadJson) as Map<String, dynamic>;
    final TransferRequestDetailSnapshot localSnapshot = await _localDataSource
        .fetchTransferDetail(
          accountId: entry.accountId,
          transferId: entry.transferLocalId,
        );
    final TransferRequestDetail? localDetail = localSnapshot.detail;
    if (localDetail == null) {
      throw StateError(
        'Local transfer ${entry.transferLocalId} no longer exists.',
      );
    }

    switch (entry.action) {
      case TransferSyncAction.create:
        await _syncCreate(entry, localDetail);
      case TransferSyncAction.update:
        await _syncUpdate(entry, localDetail);
      case TransferSyncAction.approve:
        await _syncApprove(entry, localDetail, payload);
      case TransferSyncAction.dispatch:
      case TransferSyncAction.deliver:
      case TransferSyncAction.receive:
      case TransferSyncAction.cancel:
        await _syncTransition(entry, localDetail, payload);
    }
  }

  Future<void> _syncCreate(
    TransferSyncQueueEntry entry,
    TransferRequestDetail localDetail,
  ) async {
    final TransferRequestSummary? existing = await _remoteDataSource
        .findTransferByRequestCode(localDetail.requestCode);
    final String serverId =
        existing?.id ??
        await _remoteDataSource.saveTransfer(
          fromWarehouseId: localDetail.fromWarehouseId,
          toWarehouseId: localDetail.toWarehouseId,
          transferId: null,
          notes: localDetail.notes,
          items: localDetail.items,
        );
    final TransferRequestDetail refreshed = await _remoteDataSource
        .fetchTransferDetail(transferId: serverId);
    await _localDataSource.replaceTransferDetailFromRemote(
      accountId: entry.accountId,
      detail: refreshed,
      preferredLocalId: entry.transferLocalId,
    );
  }

  Future<void> _syncUpdate(
    TransferSyncQueueEntry entry,
    TransferRequestDetail localDetail,
  ) async {
    final String serverId =
        await _localDataSource.resolveServerId(entry.transferLocalId) ??
        (await _remoteDataSource.findTransferByRequestCode(
          localDetail.requestCode,
        ))?.id ??
        '';
    if (serverId.isEmpty) {
      await _syncCreate(entry, localDetail);
      return;
    }
    await _remoteDataSource.saveTransfer(
      fromWarehouseId: localDetail.fromWarehouseId,
      toWarehouseId: localDetail.toWarehouseId,
      transferId: serverId,
      notes: localDetail.notes,
      items: localDetail.items,
    );
    final TransferRequestDetail refreshed = await _remoteDataSource
        .fetchTransferDetail(transferId: serverId);
    await _localDataSource.replaceTransferDetailFromRemote(
      accountId: entry.accountId,
      detail: refreshed,
      preferredLocalId: entry.transferLocalId,
    );
  }

  Future<void> _syncApprove(
    TransferSyncQueueEntry entry,
    TransferRequestDetail localDetail,
    Map<String, dynamic> payload,
  ) async {
    final String serverId =
        await _localDataSource.resolveServerId(entry.transferLocalId) ?? '';
    if (serverId.isEmpty) {
      await _syncCreate(entry, localDetail);
    }
    final String effectiveServerId =
        await _localDataSource.resolveServerId(entry.transferLocalId) ??
        serverId;
    final TransferRequestDetail remoteDetail = await _remoteDataSource
        .fetchTransferDetail(transferId: effectiveServerId);
    final Map<String, dynamic> approvedMap =
        (payload['approvedByItemId'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final Map<String, int> approvedByServerItemId = <String, int>{};
    for (final TransferRequestItem remoteItem in remoteDetail.items) {
      final String localItemId = await _resolveLocalItemId(
        entry.transferLocalId,
        remoteItem.productVariantId,
      );
      final int qty =
          (approvedMap[localItemId] as num?)?.toInt() ??
          (approvedMap[remoteItem.id] as num?)?.toInt() ??
          remoteItem.qtyApproved;
      approvedByServerItemId[remoteItem.id] = qty;
    }
    await _remoteDataSource.approveTransfer(
      transferId: effectiveServerId,
      approvedByItemId: approvedByServerItemId,
    );
    final TransferRequestDetail refreshed = await _remoteDataSource
        .fetchTransferDetail(transferId: effectiveServerId);
    await _localDataSource.replaceTransferDetailFromRemote(
      accountId: entry.accountId,
      detail: refreshed,
      preferredLocalId: entry.transferLocalId,
    );
  }

  Future<void> _syncTransition(
    TransferSyncQueueEntry entry,
    TransferRequestDetail localDetail,
    Map<String, dynamic> payload,
  ) async {
    final String serverId =
        await _localDataSource.resolveServerId(entry.transferLocalId) ?? '';
    if (serverId.isEmpty) {
      await _syncCreate(entry, localDetail);
    }
    final String effectiveServerId =
        await _localDataSource.resolveServerId(entry.transferLocalId) ??
        serverId;
    final String toStatus =
        payload['toStatus'] as String? ?? localDetail.status;
    await _remoteDataSource.transitionTransfer(
      transferId: effectiveServerId,
      toStatus: toStatus,
      cancellationNote: payload['cancellationNote'] as String?,
    );
    final TransferRequestDetail refreshed = await _remoteDataSource
        .fetchTransferDetail(transferId: effectiveServerId);
    await _localDataSource.replaceTransferDetailFromRemote(
      accountId: entry.accountId,
      detail: refreshed,
      preferredLocalId: entry.transferLocalId,
    );
  }

  Future<String> _resolveLocalItemId(
    String transferLocalId,
    String productVariantId,
  ) async {
    final TransferRequestDetailSnapshot snapshot = await _localDataSource
        .fetchTransferDetail(
          accountId: _sessionController.activeAccountId,
          transferId: transferLocalId,
        );
    final TransferRequestItem? item = snapshot.detail?.items
        .cast<TransferRequestItem?>()
        .firstWhere(
          (TransferRequestItem? row) =>
              row?.productVariantId == productVariantId,
          orElse: () => null,
        );
    return item?.id ?? productVariantId;
  }
}
