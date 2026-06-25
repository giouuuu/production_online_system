import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:production_inventory_system/core/config/app_env.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart';
import 'package:production_inventory_system/core/rbac/route_access_service.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_local_data_source.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_remote_data_source.dart';
import 'package:production_inventory_system/app/services/device_sync_service.dart';
import 'package:production_inventory_system/app/services/mobile_sync_status_service.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_local_data_source.dart';
import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_remote_data_source.dart';
import 'package:production_inventory_system/features/auth/0_data/repositories/auth_repository_impl.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_inventory_system/features/auth/1_domain/repositories/auth_repository.dart';
import 'package:production_inventory_system/features/auth/1_domain/use_cases/save_current_device.dart';
import 'package:production_inventory_system/features/auth/1_domain/use_cases/sign_in_with_password.dart';
import 'package:production_inventory_system/features/auth/1_domain/use_cases/sign_up_with_password.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_bloc.dart';
import 'package:production_inventory_system/features/inventory/0_data/data_sources/inventory_remote_data_source.dart';
import 'package:production_inventory_system/features/inventory/0_data/data_sources/inventory_local_data_source.dart';
import 'package:production_inventory_system/features/inventory/0_data/repositories/inventory_repository_impl.dart';
import 'package:production_inventory_system/features/inventory/1_domain/repositories/inventory_repository.dart';
import 'package:production_inventory_system/features/inventory/1_domain/services/inventory_enrollment_service.dart';
import 'package:production_inventory_system/features/production/0_data/data_sources/production_order_local_data_source.dart';
import 'package:production_inventory_system/features/production/0_data/data_sources/production_order_remote_data_source.dart';
import 'package:production_inventory_system/features/production/0_data/repositories/production_order_repository_impl.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_sync_coordinator.dart';
import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/assign_order_lines_to_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/assign_order_to_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/assign_warehouse_line_to_detail.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/check_production_order_number_exists.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/complete_order_lines_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/complete_order_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/create_production_order.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/complete_redo_production_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/hold_production_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/inspect_production_qc_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/load_production_order_list.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/load_production_stage_board.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/load_production_variant_options.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/pack_production_item_into_open_bin.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/pass_remaining_qc_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/reject_production_stage_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/release_warehouse_line_from_detail.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/resolve_held_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/send_production_item_to_stain.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/start_cutting_details.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_order_form_bloc.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_order_list_bloc.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_stage_workspace_bloc.dart';
import 'package:production_inventory_system/features/stain/0_data/data_sources/stain_local_data_source.dart';
import 'package:production_inventory_system/features/stain/0_data/data_sources/stain_remote_data_source.dart';
import 'package:production_inventory_system/features/stain/1_domain/services/stain_service.dart';
import 'package:production_inventory_system/features/transfer/0_data/data_sources/transfer_local_data_source.dart';
import 'package:production_inventory_system/features/transfer/0_data/data_sources/transfer_remote_data_source.dart';
import 'package:production_inventory_system/features/transfer/0_data/repositories/transfer_repository_impl.dart';
import 'package:production_inventory_system/features/transfer/1_domain/repositories/transfer_repository.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_sync_coordinator.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_dashboard_local_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_local_data_source.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_dashboard_service.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_storage_service.dart';

final GetIt getIt = GetIt.instance;

Future<void> initializeDependencies() async {
  await dotenv.load(fileName: '.env');
  await Supabase.initialize(
    url: AppEnv.supabaseUrl,
    anonKey: AppEnv.supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: true, // automatically refreshes session
      detectSessionInUri: true, // web only
    ),
  );

  getIt
    ..registerLazySingleton<AppLocalDatabase>(AppLocalDatabase.new)
    ..registerLazySingleton<AppSessionController>(AppSessionController.new)
    ..registerLazySingleton<SupabaseClient>(() => Supabase.instance.client)
    ..registerLazySingleton<Connectivity>(Connectivity.new)
    ..registerLazySingleton<FlutterSecureStorage>(FlutterSecureStorage.new)
    ..registerLazySingleton<AuthLocalDataSource>(
      () => AuthLocalDataSource(
        database: getIt<AppLocalDatabase>(),
        secureStorage: getIt<FlutterSecureStorage>(),
      ),
    )
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => AuthRemoteDataSource(supabaseClient: getIt<SupabaseClient>()),
    )
    ..registerLazySingleton<WarehouseRemoteDataSource>(
      () => WarehouseRemoteDataSource(supabaseClient: getIt<SupabaseClient>()),
    )
    ..registerLazySingleton<WarehouseLocalDataSource>(
      () => WarehouseLocalDataSource(database: getIt<AppLocalDatabase>()),
    )
    ..registerLazySingleton<WarehouseDashboardLocalDataSource>(
      () => WarehouseDashboardLocalDataSource(
        database: getIt<AppLocalDatabase>(),
      ),
    )
    ..registerLazySingleton<StainRemoteDataSource>(
      () => StainRemoteDataSource(supabaseClient: getIt<SupabaseClient>()),
    )
    ..registerLazySingleton<StainLocalDataSource>(
      () => StainLocalDataSource(database: getIt<AppLocalDatabase>()),
    )
    ..registerLazySingleton<RouteAccessService>(
      () => RouteAccessService(
        supabaseClient: getIt<SupabaseClient>(),
        sessionController: getIt<AppSessionController>(),
      ),
    )
    ..registerLazySingleton<InventoryRemoteDataSource>(
      () => InventoryRemoteDataSource(supabaseClient: getIt<SupabaseClient>()),
    )
    ..registerLazySingleton<InventoryLocalDataSource>(
      () => InventoryLocalDataSource(database: getIt<AppLocalDatabase>()),
    )
    ..registerLazySingleton<ProductionOrderRemoteDataSource>(
      () => ProductionOrderRemoteDataSource(
        supabaseClient: getIt<SupabaseClient>(),
      ),
    )
    ..registerLazySingleton<ProductionOrderLocalDataSource>(
      () => ProductionOrderLocalDataSource(database: getIt<AppLocalDatabase>()),
    )
    ..registerLazySingleton<TransferRemoteDataSource>(
      () => TransferRemoteDataSource(supabaseClient: getIt<SupabaseClient>()),
    )
    ..registerLazySingleton<TransferLocalDataSource>(
      () => TransferLocalDataSource(database: getIt<AppLocalDatabase>()),
    )
    ..registerLazySingleton<ProductionInventorySyncRemoteDataSource>(
      () => ProductionInventorySyncRemoteDataSource(
        supabaseClient: getIt<SupabaseClient>(),
      ),
    )
    ..registerLazySingleton<ProductionInventorySyncLocalDataSource>(
      () => ProductionInventorySyncLocalDataSource(
        database: getIt<AppLocalDatabase>(),
      ),
    )
    ..registerLazySingleton<ProductionOrderRepository>(
      () => ProductionOrderRepositoryImpl(
        localDataSource: getIt<ProductionOrderLocalDataSource>(),
        remoteDataSource: getIt<ProductionOrderRemoteDataSource>(),
        warehouseRemoteDataSource: getIt<WarehouseRemoteDataSource>(),
        routeAccessService: getIt<RouteAccessService>(),
        sessionController: getIt<AppSessionController>(),
      ),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(remoteDataSource: getIt<AuthRemoteDataSource>()),
    )
    ..registerLazySingleton<InventoryRepository>(
      () => InventoryRepositoryImpl(
        localDataSource: getIt<InventoryLocalDataSource>(),
        remoteDataSource: getIt<InventoryRemoteDataSource>(),
        sessionController: getIt<AppSessionController>(),
      ),
    )
    ..registerLazySingleton<TransferRepository>(
      () => TransferRepositoryImpl(
        localDataSource: getIt<TransferLocalDataSource>(),
        remoteDataSource: getIt<TransferRemoteDataSource>(),
        warehouseRemoteDataSource: getIt<WarehouseRemoteDataSource>(),
        sessionController: getIt<AppSessionController>(),
      ),
    )
    ..registerLazySingleton<SignInWithPassword>(
      () => SignInWithPassword(repository: getIt<AuthRepository>()),
    )
    ..registerLazySingleton<SignUpWithPassword>(
      () => SignUpWithPassword(repository: getIt<AuthRepository>()),
    )
    ..registerLazySingleton<SaveCurrentDevice>(
      () => SaveCurrentDevice(repository: getIt<AuthRepository>()),
    )
    ..registerLazySingleton<AuthPostLoginService>(
      () => AuthPostLoginService(
        authLocalDataSource: getIt<AuthLocalDataSource>(),
        authRemoteDataSource: getIt<AuthRemoteDataSource>(),
        warehouseRemoteDataSource: getIt<WarehouseRemoteDataSource>(),
        sessionController: getIt<AppSessionController>(),
        routeAccessService: getIt<RouteAccessService>(),
        productionOrderService: getIt<ProductionOrderService>(),
        inventoryEnrollmentService: getIt<InventoryEnrollmentService>(),
        warehouseStorageService: getIt<WarehouseStorageService>(),
      ),
    )
    ..registerLazySingleton<InventoryEnrollmentService>(
      () => InventoryEnrollmentService(
        inventoryRepository: getIt<InventoryRepository>(),
      ),
    )
    ..registerLazySingleton<ProductionOrderService>(
      () => ProductionOrderService(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<ProductionSyncCoordinator>(
      () => ProductionSyncCoordinator(
        connectivity: getIt<Connectivity>(),
        sessionController: getIt<AppSessionController>(),
        productionOrderService: getIt<ProductionOrderService>(),
      ),
    )
    ..registerLazySingleton<TransferService>(
      () => TransferService(repository: getIt<TransferRepository>()),
    )
    ..registerLazySingleton<TransferSyncCoordinator>(
      () => TransferSyncCoordinator(
        connectivity: getIt<Connectivity>(),
        sessionController: getIt<AppSessionController>(),
        transferService: getIt<TransferService>(),
      ),
    )
    ..registerLazySingleton<WarehouseStorageService>(
      () => WarehouseStorageService(
        localDataSource: getIt<WarehouseLocalDataSource>(),
        remoteDataSource: getIt<WarehouseRemoteDataSource>(),
      ),
    )
    ..registerLazySingleton<WarehouseDashboardService>(
      () => WarehouseDashboardService(
        localDataSource: getIt<WarehouseDashboardLocalDataSource>(),
        warehouseLocalDataSource: getIt<WarehouseLocalDataSource>(),
        remoteDataSource: getIt<WarehouseRemoteDataSource>(),
        productionLocalDataSource: getIt<ProductionOrderLocalDataSource>(),
        sessionController: getIt<AppSessionController>(),
      ),
    )
    ..registerLazySingleton<StainService>(
      () => StainService(
        localDataSource: getIt<StainLocalDataSource>(),
        remoteDataSource: getIt<StainRemoteDataSource>(),
        productionOrderService: getIt<ProductionOrderService>(),
        sessionController: getIt<AppSessionController>(),
      ),
    )
    ..registerLazySingleton<DeviceSyncService>(
      () => DeviceSyncService(
        productionOrderService: getIt<ProductionOrderService>(),
        transferService: getIt<TransferService>(),
        warehouseStorageService: getIt<WarehouseStorageService>(),
        remoteDataSource: getIt<ProductionInventorySyncRemoteDataSource>(),
        localDataSource: getIt<ProductionInventorySyncLocalDataSource>(),
        sessionController: getIt<AppSessionController>(),
      ),
    )
    ..registerLazySingleton<MobileSyncStatusService>(
      () => MobileSyncStatusService(database: getIt<AppLocalDatabase>()),
    )
    ..registerLazySingleton<LoadProductionOrderList>(
      () => LoadProductionOrderList(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<LoadProductionStageBoard>(
      () => LoadProductionStageBoard(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<LoadProductionVariantOptions>(
      () => LoadProductionVariantOptions(
        inventoryEnrollmentService: getIt<InventoryEnrollmentService>(),
      ),
    )
    ..registerLazySingleton<CheckProductionOrderNumberExists>(
      () => CheckProductionOrderNumberExists(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<CreateProductionOrder>(
      () =>
          CreateProductionOrder(repository: getIt<ProductionOrderRepository>()),
    )
    ..registerLazySingleton<AssignOrderToStage>(
      () => AssignOrderToStage(repository: getIt<ProductionOrderRepository>()),
    )
    ..registerLazySingleton<AssignOrderLinesToStage>(
      () => AssignOrderLinesToStage(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<CompleteOrderStage>(
      () => CompleteOrderStage(repository: getIt<ProductionOrderRepository>()),
    )
    ..registerLazySingleton<CompleteOrderLinesStage>(
      () => CompleteOrderLinesStage(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<AssignWarehouseLineToDetail>(
      () => AssignWarehouseLineToDetail(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<ReleaseWarehouseLineFromDetail>(
      () => ReleaseWarehouseLineFromDetail(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<StartCuttingDetails>(
      () => StartCuttingDetails(repository: getIt<ProductionOrderRepository>()),
    )
    ..registerLazySingleton<HoldProductionItem>(
      () => HoldProductionItem(repository: getIt<ProductionOrderRepository>()),
    )
    ..registerLazySingleton<InspectProductionQcItem>(
      () => InspectProductionQcItem(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<CompleteRedoProductionItem>(
      () => CompleteRedoProductionItem(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<RejectProductionStageItem>(
      () => RejectProductionStageItem(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<PassRemainingQcStage>(
      () =>
          PassRemainingQcStage(repository: getIt<ProductionOrderRepository>()),
    )
    ..registerLazySingleton<ResolveHeldItem>(
      () => ResolveHeldItem(repository: getIt<ProductionOrderRepository>()),
    )
    ..registerLazySingleton<PackProductionItemIntoOpenBin>(
      () => PackProductionItemIntoOpenBin(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerLazySingleton<SendProductionItemToStain>(
      () => SendProductionItemToStain(
        repository: getIt<ProductionOrderRepository>(),
      ),
    )
    ..registerFactory<AuthLoginBloc>(
      () => AuthLoginBloc(
        authPostLoginService: getIt<AuthPostLoginService>(),
        signInWithPassword: getIt<SignInWithPassword>(),
        signUpWithPassword: getIt<SignUpWithPassword>(),
      ),
    )
    ..registerFactory<ProductionOrderListBloc>(
      () => ProductionOrderListBloc(
        loadProductionOrderList: getIt<LoadProductionOrderList>(),
      ),
    )
    ..registerFactory<ProductionOrderFormBloc>(
      () => ProductionOrderFormBloc(
        loadProductionVariantOptions: getIt<LoadProductionVariantOptions>(),
        checkProductionOrderNumberExists:
            getIt<CheckProductionOrderNumberExists>(),
        createProductionOrder: getIt<CreateProductionOrder>(),
      ),
    )
    ..registerFactory<ProductionStageWorkspaceBloc>(
      () => ProductionStageWorkspaceBloc(
        loadProductionStageBoard: getIt<LoadProductionStageBoard>(),
        assignOrderToStage: getIt<AssignOrderToStage>(),
        assignOrderLinesToStage: getIt<AssignOrderLinesToStage>(),
        completeOrderStage: getIt<CompleteOrderStage>(),
        completeOrderLinesStage: getIt<CompleteOrderLinesStage>(),
        assignWarehouseLineToDetail: getIt<AssignWarehouseLineToDetail>(),
        releaseWarehouseLineFromDetail: getIt<ReleaseWarehouseLineFromDetail>(),
        holdProductionItem: getIt<HoldProductionItem>(),
        inspectProductionQcItem: getIt<InspectProductionQcItem>(),
        completeRedoProductionItem: getIt<CompleteRedoProductionItem>(),
        rejectProductionStageItem: getIt<RejectProductionStageItem>(),
        passRemainingQcStage: getIt<PassRemainingQcStage>(),
        resolveHeldItem: getIt<ResolveHeldItem>(),
        packProductionItemIntoOpenBin: getIt<PackProductionItemIntoOpenBin>(),
        sendProductionItemToStain: getIt<SendProductionItemToStain>(),
      ),
    );
}
