import 'package:production_system_online/app/state/app_session_controller.dart';
import 'package:production_system_online/features/production/1_domain/services/production_order_service.dart';
import 'package:production_system_online/features/stain/0_data/data_sources/stain_remote_data_source.dart';
import 'package:production_system_online/features/stain/0_data/models/stain_item.dart';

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
    required StainRemoteDataSource remoteDataSource,
    required ProductionOrderService productionOrderService,
    required AppSessionController sessionController,
  }) : _remoteDataSource = remoteDataSource,
       _productionOrderService = productionOrderService,
       _sessionController = sessionController;

  final StainRemoteDataSource _remoteDataSource;
  final ProductionOrderService _productionOrderService;
  final AppSessionController _sessionController;

  Future<StainItemsLoadResult> fetchStainItems({
    required String warehouseId,
  }) async {
    return StainItemsLoadResult(
      items: await _remoteDataSource.fetchStainItems(warehouseId: warehouseId),
      loadedFromCache: false,
    );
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
