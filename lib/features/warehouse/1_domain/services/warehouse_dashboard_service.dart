import 'package:production_system_online/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_dashboard_snapshot.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_line_job_record.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_production_stage_option.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_summary.dart';

class WarehouseDashboardService {
  const WarehouseDashboardService({
    required WarehouseRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  final WarehouseRemoteDataSource _remoteDataSource;

  Future<WarehouseDashboardSnapshot> fetchWarehouseDashboardSnapshot({
    required String warehouseId,
    required WarehouseSummary? selectedWarehouse,
  }) {
    return _remoteDataSource.fetchWarehouseDashboardSnapshot(
      warehouseId: warehouseId,
    );
  }

  Future<List<WarehouseDashboardLineRecord>> fetchWarehouseDashboardLines({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchWarehouseDashboardLines(
      warehouseId: warehouseId,
    );
  }

  Future<WarehouseLineJobsResult> fetchWarehouseLineJobs({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchWarehouseLineJobs(warehouseId: warehouseId);
  }

  Future<List<WarehouseProductionStageOption>>
  fetchActiveProductionStages() async {
    return _remoteDataSource.fetchActiveProductionStages();
  }

  Future<void> createWarehouseLine({
    required String accountId,
    required String warehouseId,
    required String name,
    required String stageId,
  }) {
    return _remoteDataSource.createWarehouseLine(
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
    return _remoteDataSource.updateWarehouseLine(
      lineId: lineId,
      warehouseId: warehouseId,
      name: name,
      stageId: stageId,
    );
  }
}
