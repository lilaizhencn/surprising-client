import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:surprising_client/src/account/kyc_status.dart';
import 'package:surprising_client/src/account/sub_account_page.dart';
import 'package:surprising_client/src/api.dart';
import 'package:surprising_client/src/models.dart';
import 'package:surprising_client/src/ui/client_theme.dart';
import 'package:surprising_client/src/ui/floating_toast.dart';
import 'package:surprising_client/src/wallet/wallet_components.dart';

void main() {
  test('ApiClient sanitizes non-ASCII device names for HTTP headers', () async {
    final api = ApiClient(const AppConfig());
    api.deviceNameLoader = () async => 'iPhone 17 Pro · 测试设备';
    final name = await api.resolveDeviceName();
    expect(name, 'iPhone 17 Pro -');
    expect(RegExp(r'^[\x20-\x7E]+$').hasMatch(name), isTrue);
  });

  test('ApiException maps aligned web error codes and hides internals', () {
    expect(
      ApiException(404, '{"message":"product is not enabled: SPOT"}').toString(),
      '该产品线暂未开放',
    );
    expect(
      ApiException(403, '{"code":"KYC_EXPIRED"}').toString(),
      '身份认证已过期，请先重新提交认证',
    );
    expect(
      ApiException(400, '{"code":"SUB_ACCOUNT_LIMIT_EXCEEDED"}').toString(),
      '子账号数量已达上限（最多 10 个）',
    );
    expect(
      ApiException(400, '{"code":"CROSS_MARGIN_ADJUSTMENT_UNSUPPORTED"}')
          .toString(),
      '仅逐仓模式支持手动调整保证金',
    );
    expect(
      ApiException(500, '{"message":"Redis Lua Valkey Aeron error"}').toString(),
      '服务暂时不可用，请稍后重试',
    );
  });

  test('blockExplorerTxUrl resolves mainstream chain explorers', () {
    expect(
      blockExplorerTxUrl('BTC', 'abc123'),
      'https://mempool.space/tx/abc123',
    );
    expect(
      blockExplorerTxUrl('TRON', 'tx99'),
      'https://tronscan.org/#/transaction/tx99',
    );
    expect(
      blockExplorerTxUrl('ETH', '0x123'),
      'https://etherscan.io/tx/0x123',
    );
    expect(
      blockExplorerTxUrl('SOL', 'sig1'),
      'https://solscan.io/tx/sig1',
    );
    expect(blockExplorerTxUrl('ETH', '   '), isNull);
  });

  test('sub-account permission and status labels are localized', () {
    expect(
      formatSubAccountPermissions('TRADE_SPOT,TRADE_CONTRACT'),
      '现货交易 · 合约交易',
    );
    expect(formatSubAccountPermissions('READONLY'), '只读');
    expect(formatSubAccountStatus('ACTIVE'), '正常');
    expect(formatSubAccountStatus('FROZEN'), '已冻结');
  });

  testWidgets('KycExpirationBanner renders only when KYC is expired', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildClientTheme(ClientTheme.dark),
        home: Scaffold(
          body: KycExpirationBanner(
            profile: const {'status': 'EXPIRED'},
            onResubmit: () => tapped = true,
          ),
        ),
      ),
    );
    expect(find.text('身份认证已过期'), findsOneWidget);
    await tester.tap(find.text('去重新认证'));
    expect(tapped, isTrue);
  });

  testWidgets('showClientToast displays top floating overlay and auto-dismisses', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildClientTheme(ClientTheme.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showClientToast(
                context,
                '委托止盈止损已保存',
                tone: ClientToastTone.success,
                duration: const Duration(milliseconds: 200),
              ),
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Trigger'));
    await tester.pump();
    expect(find.text('委托止盈止损已保存'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('委托止盈止损已保存'), findsNothing);
  });
}
