import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/stain/0_data/data_sources/stain_local_data_source.dart';
import 'package:production_inventory_system/features/stain/0_data/data_sources/stain_remote_data_source.dart';
import 'package:production_inventory_system/features/stain/0_data/models/stain_item.dart';

class StainItemsLoadResult {
  const StainItemsLoadResult({
    required this.items,
    required this.loadedFromCache,
  });

  final List<StainItem> items;
  final bool loadedFromCache;
}

class StainService {
  const StainService({
    required StainLocalDataSource localDataSource,
    required StainRemoteDataSource remoteDataSource,
    required ProductionOrderService productionOrderService,
    required AppSessionController sessionController,
  }) : _localDataSource = localDataSource,
       _remoteDataSource = remoteDataSource,
       _productionOrderService = productionOrderService,
       _sessionController = sessionController;

  final StainLocalDataSource _localDataSource;
  final StainRemoteDataSource _remoteDataSource;
  final ProductionOrderService _productionOrderService;
  final AppSessionController _sessionController;

  Future<StainItemsLoadResult> fetchStainItems({
    required String warehouseId,
  }) async {
    final List<StainItem> localItems = await _localDataSource.fetchStainItems(
      warehouseId: warehouseId,
    );
    if (_sessionController.isOfflineMode || localItems.isNotEmpty) {
      return StainItemsLoadResult(
        items: localItems,
        loadedFromCache: true,
      );
    }

    try {
      return StainItemsLoadResult(
        items: await _remoteDataSource.fetchStainItems(warehouseId: warehouseId),
        loadedFromCache: false,
      );
    } catch (_) {
      return StainItemsLoadResult(
        items: localItems,
        loadedFromCache: true,
      );
    }
  }

  Future<void> returnItemFromStain({
    required String productionItemId,
  }) async {
    await _productionOrderService.returnProductionItemFromStain(
      productionItemId: productionItemId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  Future<void> rejectItemFromStain({
    required String productionItemId,
    String? reason,
  }) async {
    await _productionOrderService.rejectProductionItemFromStain(
      productionItemId: productionItemId,
      reason: reason,
    );
    _sessionController.notifyProductionDataChanged();
  }
}
