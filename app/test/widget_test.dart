import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import 'package:yuansp_app/app/app.dart';
import 'package:yuansp_app/core/database/app_database.dart';
import 'package:yuansp_app/core/providers/app_providers.dart';

void main() {
  drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('YuanspApp 响应式架构与核心流程 Widget 测试', () {
    Future<AppDatabase> createSeededDb() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const demoSource = SourceManifest(
        id: 'test.blender.demo',
        name: '测试开源影院',
        version: '2.0.0',
        engineType: SourceEngineType.catalog,
        capabilities: [
          SourceCapability.home,
          SourceCapability.search,
          SourceCapability.detail,
          SourceCapability.play,
        ],
        config: {
          'tabs': [
            {
              'id': 'featured',
              'title': '精选推荐',
              'target': {'type': 'category', 'id': 'featured', 'title': '精选推荐'},
            },
          ],
          'sections': [
            {
              'id': 'sec_1',
              'title': '开源大片',
              'layoutHint': 'posterGrid',
              'items': [
                {
                  'id': 'bbb',
                  'sourceId': 'test.blender.demo',
                  'title': '大雄兔 Big Buck Bunny',
                  'subtitle': 'CC-BY 开源测试电影',
                  'badge': '1080P',
                  'score': '9.6',
                  'detailTarget': {
                    'type': 'detail',
                    'id': 'bbb',
                    'title': '大雄兔 Big Buck Bunny',
                  },
                },
              ],
            },
          ],
        },
      );
      final now = DateTime.now();
      await db.upsertInstalledSource(
        InstalledSourcesCompanion(
          id: const drift.Value('test.blender.demo'),
          name: const drift.Value('测试开源影院'),
          version: const drift.Value('2.0.0'),
          engineType: const drift.Value('catalog'),
          manifestJson: drift.Value(jsonEncode(demoSource.toJson())),
          enabled: const drift.Value(true),
          isHidden: const drift.Value(false),
          sortOrder: const drift.Value(0),
          installedAt: drift.Value(now),
          updatedAt: drift.Value(now),
        ),
      );
      return db;
    }

    Widget buildTestHost({
      required AppDatabase db,
      required Size viewportSize,
      required Directory tempRoot,
    }) {
      return MediaQuery(
        data: MediaQueryData(size: viewportSize),
        child: ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            appRuntimeDirsProvider.overrideWithValue(
              AppRuntimeDirs(
                proxyCacheDir: tempRoot,
                downloadDir: tempRoot,
              ),
            ),
            jsRuntimeBridgeProvider.overrideWithValue(NoopJsRuntimeBridge()),
          ],
          child: const YuanspApp(),
        ),
      );
    }

    Future<void> cleanupTreeAndDb(
      WidgetTester tester,
      AppDatabase db,
      Directory tempRoot,
    ) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() async {
        await db.close();
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });
    }

    testWidgets('手机窄屏渲染底部 NavigationBar 并正常展示首页源片单', (tester) async {
      final db = (await tester.runAsync(createSeededDb))!;
      final tempRoot = Directory.systemTemp.createTempSync('ysp_wt_phone_');

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestHost(
          db: db,
          viewportSize: const Size(390, 844),
          tempRoot: tempRoot,
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();

      // 验证手机底部四 Tab 导航存在
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('首页'), findsWidgets);
      expect(find.text('源管理'), findsOneWidget);
      expect(find.text('工具箱'), findsOneWidget);
      expect(find.text('书架'), findsOneWidget);

      // 验证内置测试源卡片正常加载渲染
      expect(find.text('测试开源影院'), findsWidgets);
      expect(find.text('大雄兔 Big Buck Bunny'), findsOneWidget);

      await cleanupTreeAndDb(tester, db, tempRoot);
    });

    testWidgets('平板宽屏自动切换左侧 NavigationRail 响应式布局', (tester) async {
      final db = (await tester.runAsync(createSeededDb))!;
      final tempRoot = Directory.systemTemp.createTempSync('ysp_wt_tablet_');

      await tester.binding.setSurfaceSize(const Size(920, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestHost(
          db: db,
          viewportSize: const Size(920, 720),
          tempRoot: tempRoot,
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();

      // 宽屏下底部 NavigationBar 应切换为左侧 NavigationRail
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await cleanupTreeAndDb(tester, db, tempRoot);
    });
  });
}
