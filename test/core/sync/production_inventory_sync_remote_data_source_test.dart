import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_remote_data_source.dart';

void main() {
  group('collectPagedSyncRows', () {
    test('keeps loading until a short page is returned', () async {
      final List<(int, int)> requests = <(int, int)>[];

      final List<Map<String, dynamic>> rows = await collectPagedSyncRows(
        pageSize: 1000,
        loadPage: (int offset, int end) async {
          requests.add((offset, end));
          if (offset == 0) {
            return List<Map<String, dynamic>>.generate(1000, (int index) {
              return <String, dynamic>{'id': 'row-${index + 1}'};
            });
          }
          if (offset == 1000) {
            return List<Map<String, dynamic>>.generate(1000, (int index) {
              return <String, dynamic>{'id': 'row-${index + 1001}'};
            });
          }
          if (offset == 2000) {
            return List<Map<String, dynamic>>.generate(1000, (int index) {
              return <String, dynamic>{'id': 'row-${index + 2001}'};
            });
          }
          return <Map<String, dynamic>>[];
        },
      );

      expect(rows, hasLength(3000));
      expect(rows.first['id'], 'row-1');
      expect(rows.last['id'], 'row-3000');
      expect(requests, <(int, int)>[
        (0, 999),
        (1000, 1999),
        (2000, 2999),
        (3000, 3999),
      ]);
    });

    test(
      'stops after the first page when fewer than page size rows exist',
      () async {
        final List<(int, int)> requests = <(int, int)>[];

        final List<Map<String, dynamic>> rows = await collectPagedSyncRows(
          pageSize: 1000,
          loadPage: (int offset, int end) async {
            requests.add((offset, end));
            return List<Map<String, dynamic>>.generate(250, (int index) {
              return <String, dynamic>{'id': 'row-${index + 1}'};
            });
          },
        );

        expect(rows, hasLength(250));
        expect(requests, <(int, int)>[(0, 999)]);
      },
    );
  });
}
