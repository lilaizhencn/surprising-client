import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:surprising_client/src/api.dart';
import 'package:surprising_client/src/models.dart';

void main() {
  test(
    'RealtimeClient sends order.place/cancel over authenticated WS and handles order.result & order.error',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final received = <Map<String, dynamic>>[];
      server.listen((HttpRequest request) async {
        if (!WebSocketTransformer.isUpgradeRequest(request)) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        final ws = await WebSocketTransformer.upgrade(request);
        ws.listen((dynamic raw) {
          final frame = jsonDecode(raw as String) as Map<String, dynamic>;
          received.add(frame);
          final op = frame['op'];
          if (op == 'authenticate') {
            ws.add(
              jsonEncode({'op': 'authenticated', 'id': frame['id'], 'userId': 42}),
            );
          } else if (op == 'order.place') {
            ws.add(
              jsonEncode({
                'op': 'order.result',
                'id': frame['id'],
                'productLine': frame['productLine'],
                'data': {
                  'commandId': 'cmd-1',
                  'outcome': 'TERMINAL',
                  'code': 'NONE',
                  'orderId': 9001,
                  'userId': 42,
                  'instrumentId': '15001',
                  'side': 'BUY',
                  'orderType': 'LIMIT',
                  'timeInForce': 'GTC',
                  'status': 'OPEN',
                  'priceTicks': 100,
                  'quantitySteps': 1,
                  'executedQuantitySteps': 0,
                  'remainingQuantitySteps': 1,
                },
              }),
            );
          } else if (op == 'order.cancel') {
            ws.add(
              jsonEncode({
                'op': 'order.error',
                'id': frame['id'],
                'productLine': frame['productLine'],
                'error': 'INSUFFICIENT_BALANCE',
                'data': {
                  'code': 'INSUFFICIENT_BALANCE',
                  'httpStatus': 409,
                  'message': 'INSUFFICIENT_BALANCE',
                },
              }),
            );
          }
        });
      });

      final config = AppConfig(
        gatewayBaseUrl: 'http://127.0.0.1:${server.port}',
        websocketUrl: 'ws://127.0.0.1:${server.port}/ws',
      );
      final realtime = RealtimeClient(config);
      final api = ApiClient(config)..tradingRealtime = realtime;
      final authed = Completer<void>();

      await realtime.connect(
        accessToken: 'tok-42',
        userId: 42,
        onEvent: (event) {
          if (event['op'] == 'authenticated' && !authed.isCompleted) {
            authed.complete();
          }
        },
        onError: (_) {},
      );
      await authed.future.timeout(const Duration(seconds: 5));
      expect(realtime.isTradingReadyForUser(42), isTrue);

      final placed = await api.placeOrder(
        userId: 42,
        symbol: '15001',
        side: 'BUY',
        orderType: 'LIMIT',
        timeInForce: 'GTC',
        priceTicks: 100,
        quantitySteps: 1,
        marginMode: 'CROSS',
        positionSide: 'NET',
        reduceOnly: false,
        postOnly: false,
        productLine: 'LINEAR_PERPETUAL',
        clientOrderId: 'cli-ws-1',
      );
      expect(placed.orderId, 9001);
      expect(
        received.any(
          (f) => f['op'] == 'order.place' && f['productLine'] == 'LINEAR_PERPETUAL',
        ),
        isTrue,
      );

      await expectLater(
        api.cancelOrder(42, 9001, productLine: 'LINEAR_PERPETUAL'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.message, 'message', 'INSUFFICIENT_BALANCE'),
        ),
      );
      expect(realtime.isTradingReadyForUser(42), isTrue);

      await realtime.close();
      api.dispose();
      await server.close(force: true);
    },
  );
}
