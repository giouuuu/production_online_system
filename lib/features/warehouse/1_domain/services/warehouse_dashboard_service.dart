import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/features/production/0_data/data_sources/production_order_local_data_source.dart';
import 'package:production_inventory_system/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_dashboard_local_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_local_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_dashboard_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_line_job_record.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_production_stage_option.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class WarehouseDashboardService {
  const WarehouseDashboardService({
    required WarehouseDashboardLocalDataSource localDataSource,
    required WarehouseLocalDataSource warehouseLocalDataSource,
    required WarehouseRemoteDataSource remoteDataSource,
    required ProductionOrderLocalDataSource productionLocalDataSource,
    required AppSessionController sessionController,
  }) : _localDataSource = localDataSource,
       _warehouseLocalDataSource = warehouseLocalDataSource,
       _remoteDataSource = remoteDataSource,
       _productionLocalDataSource = productionLocalDataSource,
       _sessionController = sessionController;

  final WarehouseDashboardLocalDataSource _localDataSource;
  final WarehouseLocalDataSource _warehouseLocalDataSource;
  final WarehouseRemoteDataSource _remoteDataSource;
  final ProductionOrderLocalDataSource _productionLocalDataSource;
  final AppSessionController _sessionController;

  Future<WarehouseDashboardSnapshot> fetchWarehouseDashboardSnapshot({
    required String warehouseId,
    required WarehouseSummary? selectedWarehouse,
  }) async {
    return _localDataSource.fetchWarehouseDashboardSnapshot(
      warehouseId: warehouseId,
      selectedWarehouse: selectedWarehouse,
    );
  }

  Future<List<WarehouseDashboardLineRecord>> fetchWarehouseDashboardLines({
    required String warehouseId,
  }) async {
    return _fetchLocalDashboardLines(warehouseId: warehouseId);
  }

  Future<WarehouseLineJobsResult> fetchWarehouseLineJobs({
    required String warehouseId,
  }) async {
    return _localDataSource.fetchWarehouseLineJobs(warehouseId: warehouseId);
  }

  Future<List<WarehouseProductionStageOption>>
  fetchActiveProductionStages() async {
    final List<WarehouseProductionStageOption> localStages =
        await _localDataSource.fetchActiveProductionStages();
    if (_sessionController.isOfflineMode || localStages.isNotEmpty) {
      return localStages;
    }

    try {
      return await _remoteDataSource.fetchActiveProductionStages();
    } catch (_) {
      return localStages;
    }
  }

  Future<void> createWarehouseLine({
    required String accountId,
    required String warehouseId,
    required String name,
    required String stageId,
  }) {
    return _warehouseLocalDataSource.createWarehouseLine(
      accountId: accountId,
      warehouseId: warehouseId,
      name: name,
      stageId: stageId,
    );
  }

  Future<void> updateWarehouseLine({
    required String lineId,
    required String accountId,
    required String warehouseId,
    required String name,
    required String stageId,
  }) {
    return _warehouseLocalDataSource.updateWarehouseLine(
      lineId: lineId,
      warehouseId: warehouseId,
      name: name,
      stageId: stageId,
    );
  }

  Future<List<WarehouseDashboardLineRecord>> _fetchLocalDashboardLines({
    required String warehouseId,
  }) async {
    final List<WarehouseLineRecord> rows = await _productionLocalDataSource
        .getWarehouseLines(warehouseIds: <String>[warehouseId]);
    return rows
        .map(
          (WarehouseLineRecord row) => WarehouseDashboardLineRecord(
            id: row.id,
            warehouseId: row.warehouseId,
            name: row.name,
            reference: row.id.substring(0, row.id.length.clamp(0, 8)),
            stageCode: row.stageCode,
            stageName: row.stageName,
            createdAt: row.createdAt,
            updatedAt: row.updatedAt,
            isWorking: row.isWorking,
          ),
        )
        .toList(growable: false);
  }
}
