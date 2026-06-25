import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart';
import 'package:production_inventory_system/features/auth/0_data/models/auth_user_profile.dart';
import 'package:production_inventory_system/features/auth/0_data/models/offline_cached_account_summary.dart';
import 'package:production_inventory_system/features/auth/0_data/models/offline_session_snapshot.dart';
import 'package:production_inventory_system/features/auth/0_data/models/remembered_auth_credentials.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class AuthLocalDataSource {
  const AuthLocalDataSource({
    required AppLocalDatabase database,
    required FlutterSecureStorage secureStorage,
  }) : _database = database,
       _secureStorage = secureStorage;

  final AppLocalDatabase _database;
  final FlutterSecureStorage _secureStorage;

  static const String _passwordStorageKey = 'remembered_auth_password';
  static const String _accountPasswordStoragePrefix = 'offline_password_';

  Future<RememberedAuthCredentials?> loadRememberedCredentials() async {
    final RememberedCredential? saved = await _database
        .loadRememberedCredentials();
    if (saved == null) {
      return null;
    }

    final String? password = await _readStoredPassword();
    if (password == null || password.isEmpty) {
      return RememberedAuthCredentials(email: saved.email, password: '');
    }

    final String storedHash = saved.password;
    if (storedHash.isNotEmpty && storedHash != _hashPassword(password)) {
      await clearRememberedCredentials();
      return null;
    }

    return RememberedAuthCredentials(email: saved.email, password: password);
  }

  Future<void> saveRememberedCredentials({
    required String accountId,
    required String email,
    required String password,
  }) async {
    await _writeStoredPassword(password);
    await _writeStoredAccountPassword(accountId: accountId, password: password);
    await _database.saveRememberedCredentials(
      email: email,
      passwordHash: _hashPassword(password),
    );
  }

  Future<void> clearRememberedCredentials() async {
    await _deleteStoredPassword();
    await _database.clearRememberedCredentials();
  }

  Future<bool> matchesRememberedCredentials({
    required String email,
    required String password,
  }) async {
    final RememberedAuthCredentials? remembered =
        await loadRememberedCredentials();
    if (remembered == null) {
      return false;
    }

    final String normalizedEmail = email.trim().toLowerCase();
    final String rememberedEmail = remembered.email.trim().toLowerCase();
    if (normalizedEmail.isEmpty ||
        rememberedEmail.isEmpty ||
        normalizedEmail != rememberedEmail) {
      return false;
    }

    return remembered.password == password;
  }

  Future<void> cacheOfflineSessionSnapshot({
    required AuthUserProfile userProfile,
    required List<WarehouseSummary> availableWarehouses,
    required WarehouseSummary? selectedWarehouse,
    required Map<String, AdminRouteAccessDto> routeAccessByPath,
    DateTime? lastSyncedAt,
  }) async {
    final DateTime effectiveSyncTime = lastSyncedAt ?? DateTime.now();

    await _database.saveCachedAccount(
      accountId: userProfile.id,
      email: userProfile.email,
      firstName: userProfile.firstName,
      middleName: userProfile.middleName,
      lastName: userProfile.lastName,
      selectedWarehouseId: selectedWarehouse?.id,
      lastSyncedAt: effectiveSyncTime,
    );

    await _database.replaceCachedWarehouses(
      accountId: userProfile.id,
      warehouses: availableWarehouses
          .map(
            (WarehouseSummary warehouse) => CachedWarehousesCompanion.insert(
              accountId: userProfile.id,
              warehouseId: warehouse.id,
              code: warehouse.code,
              name: warehouse.name,
              isActive: Value(warehouse.isActive),
              membershipStatus: Value(warehouse.membershipStatus),
              updatedAt: Value(DateTime.now()),
            ),
          )
          .toList(),
    );

    if (selectedWarehouse != null) {
      await _database.replaceCachedRouteAccess(
        accountId: userProfile.id,
        warehouseId: selectedWarehouse.id,
        accessRows: routeAccessByPath.entries
            .map(
              (MapEntry<String, AdminRouteAccessDto> entry) =>
                  CachedRouteAccessCompanion.insert(
                    accountId: userProfile.id,
                    warehouseId: selectedWarehouse.id,
                    routeLocation: entry.key,
                    canView: Value(entry.value.canView),
                    canCreate: Value(entry.value.canCreate),
                    canUpdate: Value(entry.value.canUpdate),
                    canDelete: Value(entry.value.canDelete),
                    updatedAt: Value(DateTime.now()),
                  ),
            )
            .toList(),
      );
      await _database.saveSyncCheckpoint(
        accountId: userProfile.id,
        checkpointKey: 'auth_phase_1_snapshot',
        warehouseId: selectedWarehouse.id,
        lastSyncedAt: effectiveSyncTime,
      );
    }
  }

  Future<List<OfflineCachedAccountSummary>> loadCachedAccounts() async {
    final List<CachedAccount> accounts = await _database.loadCachedAccounts();
    final List<OfflineCachedAccountSummary> results =
        <OfflineCachedAccountSummary>[];

    for (final CachedAccount account in accounts) {
      final List<CachedWarehouse> warehouses = await _database
          .loadCachedWarehouses(account.accountId);
      final CachedWarehouse? selectedWarehouse = warehouses
          .cast<CachedWarehouse?>()
          .firstWhere(
            (CachedWarehouse? warehouse) =>
                warehouse?.warehouseId == account.selectedWarehouseId,
            orElse: () => null,
          );
      final AuthUserProfile profile = _profileFromCachedAccount(account);
      final CachedAccountPin? pin = await _database.loadCachedAccountPin(
        account.accountId,
      );
      results.add(
        OfflineCachedAccountSummary(
          accountId: account.accountId,
          displayName: profile.displayName,
          initials: profile.initials,
          email: account.email,
          lastSyncedAt: account.lastSyncedAt,
          selectedWarehouseName: selectedWarehouse?.name,
          hasSelectedWarehouse: selectedWarehouse != null,
          hasPin: pin != null,
        ),
      );
    }

    return results;
  }

  Future<OfflineSessionSnapshot?> loadLatestOfflineSessionSnapshot() async {
    final List<CachedAccount> accounts = await _database.loadCachedAccounts();
    if (accounts.isEmpty) {
      return null;
    }

    return loadOfflineSessionSnapshot(accounts.first.accountId);
  }

  Future<OfflineSessionSnapshot?> loadOfflineSessionSnapshot(
    String accountId,
  ) async {
    final CachedAccount? account = await _database.loadCachedAccount(accountId);
    if (account == null) {
      return null;
    }

    final List<CachedWarehouse> warehouses = await _database
        .loadCachedWarehouses(accountId);
    final List<WarehouseSummary> availableWarehouses = warehouses
        .map(
          (CachedWarehouse warehouse) => WarehouseSummary(
            id: warehouse.warehouseId,
            code: warehouse.code,
            name: warehouse.name,
            isActive: warehouse.isActive,
            membershipStatus: warehouse.membershipStatus,
          ),
        )
        .toList();

    final WarehouseSummary? selectedWarehouse = availableWarehouses
        .cast<WarehouseSummary?>()
        .firstWhere(
          (WarehouseSummary? warehouse) =>
              warehouse?.id == account.selectedWarehouseId,
          orElse: () => null,
        );

    final Map<String, AdminRouteAccessDto> routeAccessByPath =
        <String, AdminRouteAccessDto>{};
    if (selectedWarehouse != null) {
      final List<CachedRouteAccessData> cachedRouteAccess = await _database
          .loadCachedRouteAccess(
            accountId: accountId,
            warehouseId: selectedWarehouse.id,
          );
      for (final CachedRouteAccessData entry in cachedRouteAccess) {
        routeAccessByPath[entry.routeLocation] = AdminRouteAccessDto(
          canView: entry.canView,
          canCreate: entry.canCreate,
          canUpdate: entry.canUpdate,
          canDelete: entry.canDelete,
        );
      }
    }

    return OfflineSessionSnapshot(
      accountId: accountId,
      userProfile: _profileFromCachedAccount(account),
      availableWarehouses: availableWarehouses,
      selectedWarehouse: selectedWarehouse,
      allowedRouteLocations: routeAccessByPath.entries
          .where(
            (MapEntry<String, AdminRouteAccessDto> entry) =>
                entry.value.canView,
          )
          .map((MapEntry<String, AdminRouteAccessDto> entry) => entry.key)
          .toSet(),
      routeAccessByPath: routeAccessByPath,
      lastSyncedAt: account.lastSyncedAt,
    );
  }

  AuthUserProfile _profileFromCachedAccount(CachedAccount account) {
    return AuthUserProfile(
      id: account.accountId,
      email: account.email,
      firstName: account.firstName,
      middleName: account.middleName,
      lastName: account.lastName,
    );
  }

  Future<bool> hasPinForAccount(String accountId) async {
    final CachedAccountPin? pin = await _database.loadCachedAccountPin(
      accountId,
    );
    return pin != null;
  }

  Future<void> saveAccountPin({
    required String accountId,
    required String pin,
  }) async {
    final String normalizedPin = pin.trim();
    final String salt = _generateSalt();
    await _database.saveCachedAccountPin(
      accountId: accountId,
      pinHash: _hashPin(pin: normalizedPin, salt: salt),
      pinSalt: salt,
    );
  }

  Future<bool> verifyAccountPin({
    required String accountId,
    required String pin,
  }) async {
    final CachedAccountPin? cachedPin = await _database.loadCachedAccountPin(
      accountId,
    );
    if (cachedPin == null) {
      return false;
    }

    final String normalizedPin = pin.trim();
    final String candidateHash = _hashPin(
      pin: normalizedPin,
      salt: cachedPin.pinSalt,
    );
    return candidateHash == cachedPin.pinHash;
  }

  Future<String?> loadStoredPasswordForAccount(String accountId) {
    return _readStoredAccountPassword(accountId);
  }

  Future<CachedAccount?> loadCachedAccountByEmail(String email) {
    return _database.loadCachedAccountByEmail(email);
  }

  String _hashPassword(String password) {
    return sha256.convert(utf8.encode(password)).toString();
  }

  String _hashPin({required String pin, required String salt}) {
    return sha256.convert(utf8.encode('$salt:$pin')).toString();
  }

  String _generateSalt() {
    const String alphabet =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final Random random = Random.secure();
    return List<String>.generate(
      16,
      (_) => alphabet[random.nextInt(alphabet.length)],
      growable: false,
    ).join();
  }

  Future<String?> _readStoredPassword() async {
    try {
      return await _secureStorage.read(key: _passwordStorageKey);
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Returning remembered email only.',
      );
      return null;
    }
  }

  Future<void> _writeStoredPassword(String password) async {
    try {
      await _secureStorage.write(key: _passwordStorageKey, value: password);
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Password was not saved securely.',
      );
    }
  }

  Future<void> _deleteStoredPassword() async {
    try {
      await _secureStorage.delete(key: _passwordStorageKey);
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Nothing to clear from secure storage.',
      );
    }
  }

  Future<String?> _readStoredAccountPassword(String accountId) async {
    try {
      return await _secureStorage.read(
        key: '$_accountPasswordStoragePrefix$accountId',
      );
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Returning no account password.',
      );
      return null;
    }
  }

  Future<void> _writeStoredAccountPassword({
    required String accountId,
    required String password,
  }) async {
    try {
      await _secureStorage.write(
        key: '$_accountPasswordStoragePrefix$accountId',
        value: password,
      );
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Account password was not saved securely.',
      );
    }
  }
}
