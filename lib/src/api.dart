import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'models.dart';
import 'smdb_codec.dart';
import 'option_market.dart';
import 'account_records.dart';
import 'c2c_models.dart';
import 'account/kyc_status.dart';
import 'legal/legal_models.dart';

part 'c2c_api.dart';

int? _fundingPrecision(String? scale, Object? chainDecimals) {
  if (scale == null ||
      !RegExp(r'^10*$').hasMatch(scale) ||
      scale.length > 37 ||
      chainDecimals is! int ||
      chainDecimals < 0 ||
      chainDecimals > 36) {
    return null;
  }
  return math.min(scale.length - 1, chainDecimals);
}

class ApiClient {
  ApiClient(
    this.config, {
    HttpClient? httpClient,
    this.requestTimeout = const Duration(seconds: 20),
    this.uploadTimeout = const Duration(seconds: 90),
    this.maxResponseBytes = 8 * 1024 * 1024,
    this.maxDownloadBytes = 20 * 1024 * 1024,
  }) : _httpClient = httpClient ?? HttpClient() {
    if (requestTimeout <= Duration.zero ||
        uploadTimeout <= Duration.zero ||
        maxResponseBytes <= 0 ||
        maxDownloadBytes <= 0) {
      throw ArgumentError('请求截止时间和响应大小限制必须大于零');
    }
    _httpClient.connectionTimeout = const Duration(seconds: 5);
  }

  final AppConfig config;
  RealtimeClient? tradingRealtime;
  List<Instrument> instrumentCatalog = [];
  final HttpClient _httpClient;
  final Duration requestTimeout;
  final Duration uploadTimeout;
  final int maxResponseBytes;
  final int maxDownloadBytes;
  final _pendingRequests = <_HttpRequestScope>{};
  bool _disposed = false;

  /// Cancel requests when their screen, product or session is no longer current.
  void cancelPendingRequests() {
    for (final request in _pendingRequests.toList()) {
      request.cancel(const ApiRequestCancelled());
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    cancelPendingRequests();
    _httpClient.close(force: true);
    onSessionExpired = null;
    onLegalReviewRequired = null;
    onLegalReviewCompleted = null;
    clearLegalAcceptance();
  }

  Future<T> _withRequest<T>(
    Future<T> Function(_HttpRequestScope scope) operation, {
    Duration? timeout,
    ApiRequestCancellation? cancellation,
  }) async {
    if (_disposed) throw const ApiRequestCancelled();
    final scope = _HttpRequestScope(timeout ?? requestTimeout);
    _pendingRequests.add(scope);
    void cancel() => scope.cancel(const ApiRequestCancelled());
    cancellation?._listen(cancel);
    try {
      final value = await scope.run(() => operation(scope));
      scope.checkActive();
      return value;
    } finally {
      cancellation?._listeners.remove(cancel);
      scope.close();
      _pendingRequests.remove(scope);
    }
  }

  String? _accessToken;
  int? _sessionUserId;
  int? _operatingUserId;
  bool switchingOperatingAccount = false;

  Future<String> Function()? deviceIdLoader;
  Future<String>? _deviceId;
  Future<String?> Function()? deviceNameLoader;
  Future<String>? _deviceName;

  static String newDeviceId() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static bool isDeviceId(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  Future<String> resolveDeviceId() => _deviceId ??=
      Future<String>.sync(() => deviceIdLoader?.call() ?? newDeviceId())
          .then((value) {
            if (!isDeviceId(value)) {
              throw const FormatException('设备标识不可用');
            }
            return value.toLowerCase();
          })
          .catchError((Object error, StackTrace stack) {
            _deviceId = null;
            Error.throwWithStackTrace(error, stack);
          });

  Future<String> resolveDeviceName() => _deviceName ??=
      Future<String?>.sync(() => deviceNameLoader?.call())
          .catchError((Object _) => null)
          .then((value) {
            final sanitized = _sanitizeHeaderAscii(value ?? '');
            if (sanitized.isNotEmpty) return sanitized;
            return _fallbackDeviceName();
          });

  static String _sanitizeHeaderAscii(String value) {
    final ascii = value
        .replaceAll('·', '-')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return ascii.length > 120 ? ascii.substring(0, 120).trim() : ascii;
  }

  static String _fallbackDeviceName() {
    if (Platform.isIOS) return 'iPhone (iOS)';
    if (Platform.isAndroid) return 'Android';
    if (Platform.isMacOS) return 'Mac (macOS)';
    if (Platform.isWindows) return 'Windows PC';
    if (Platform.isLinux) return 'Linux PC';
    return 'Surprising App';
  }

  Future<void> Function()? onSessionExpired;
  void Function()? onLegalReviewRequired;
  void Function()? onLegalReviewCompleted;
  String _legalAcceptance = '';
  void clearLegalAcceptance() {
    _legalAcceptance = '';
  }

  void setLegalAcceptance(List<LegalDocument> documents) {
    if (documents.length > 10 ||
        documents.map((item) => item.revisionId).toSet().length !=
            documents.length) {
      throw const FormatException('协议版本无效');
    }
    _legalAcceptance = documents
        .map((item) => '${item.revisionId}:${item.locale}')
        .join(',');
  }

  Future<List<LegalDocument>> legalDocuments(
    String locale, {
    ApiRequestCancellation? cancellation,
  }) async {
    final value = await _withRequest(
      (scope) => _sendAuthenticated(
        'GET',
        '/api/v1/legal/current',
        query: {'locale': locale},
        scope: scope,
      ),
      cancellation: cancellation,
    );
    if (value is! List || value.length > 10) {
      throw const FormatException('协议响应不完整');
    }
    final documents = value
        .map((item) => LegalDocument.fromJson(asMap(item)))
        .toList();
    if (documents.map((item) => item.type).toSet().length != documents.length ||
        documents.any((item) => item.locale != locale)) {
      throw const FormatException('协议语言或编号不匹配');
    }
    return documents;
  }

  void setSession(AuthSession? session) {
    _sessionUserId = session?.user.userId;
    _operatingUserId = session?.operatingUserId;
    _accessToken = session?.accessToken;
  }

  void setAccessToken(String? accessToken) {
    _sessionUserId = null;
    _operatingUserId = null;
    _accessToken = accessToken == null || accessToken.trim().isEmpty
        ? null
        : accessToken.trim();
  }

  /// 向网关确认当前令牌对应的会话是否还有效，并取回最新的用户资料。
  /// 响应不带令牌；会话令牌沿用本地保存的那一个。401/403 表示会话已失效。
  Future<Map<String, dynamic>> userPreferences() async =>
      asMap(await _send('GET', '/api/v1/auth/preferences'));

  Future<Map<String, dynamic>> saveUserPreferences({
    String? language,
    String? currency,
  }) async {
    final body = <String, dynamic>{};
    if (language != null && language.trim().isNotEmpty) {
      body['language'] = language.trim();
    }
    if (currency != null && currency.trim().isNotEmpty) {
      body['currency'] = currency.trim();
    }
    return put('/api/v1/auth/preferences', body);
  }

  Future<AuthSession> currentSession() async {
    final response = await _withRequest(
      (scope) => _sendOnce('GET', '/api/v1/auth/session', scope: scope),
    );
    return AuthSession.fromJson(asMap(response));
  }

  Future<AuthUser> currentUser() async => (await currentSession()).user;

  Future<AuthSession> switchOperatingAccount(int userId) async {
    final response = await post(
      '/api/v1/sub-account/operating-account',
      {'userId': userId},
    );
    return AuthSession.fromJson(response);
  }

  /// 尽力通知网关结束这个会话；失败不影响本地退出。
  Future<void> endRemoteSession(String token) async {
    try {
      final request = await _httpClient
          .postUrl(
            Uri.parse(
              config.gatewayBaseUrl,
            ).replace(path: '/api/v1/auth/logout'),
          )
          .timeout(const Duration(seconds: 5));
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.contentType = ContentType.json;
      request.write('{}');
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      await response.drain<void>();
    } catch (_) {
      // 网关不可达时会话在 Valkey 里自然过期，本地已清除令牌。
    }
  }

  Future<AuthSession> register({
    required String password,
    required String email,
    bool phone = false,
    String? inviteCode,
  }) async {
    final json = await post('/api/v1/auth/register', {
      'password': password,
      if (phone) 'phone': email else 'email': email,
      if (inviteCode != null && inviteCode.trim().isNotEmpty)
        'inviteCode': inviteCode.trim(),
    });
    return AuthSession.fromJson(json);
  }

  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final json = await post('/api/v1/auth/login', {
      'identifier': username,
      'password': password,
    });
    if (json['requiresVerification'] == true) {
      throw LoginChallenge.fromJson(json);
    }
    return AuthSession.fromJson(json);
  }

  Future<AuthSession> verifyLogin(
    LoginChallenge challenge,
    Map<String, String> codes,
  ) async {
    return AuthSession.fromJson(
      await post('/api/v1/auth/login/verify', {
        'challengeToken': challenge.token,
        ...codes,
      }),
    );
  }

  Future<bool> verifyEmail(AuthSession session, String code) async {
    setAccessToken(session.accessToken);
    final response = await _send(
      'POST',
      '/api/v1/auth/verify-email',
      body: {'email': session.user.email, 'code': code},
    );
    return response == true ||
        (response is Map && response['verified'] == true);
  }

  Future<Map<String, dynamic>> resendEmailVerification(AuthSession session) {
    setAccessToken(session.accessToken);
    return post('/api/v1/auth/resend-email-verification', {});
  }

  Future<bool> forgotPassword(String identifier) async {
    final json = await post('/api/v1/auth/forgot-password', {
      'identifier': identifier,
    });
    return json['accepted'] != false;
  }

  Future<bool> resetPassword({
    required String identifier,
    required String code,
    required String newPassword,
  }) async {
    final json = await post('/api/v1/auth/reset-password', {
      'identifier': identifier,
      'code': code,
      'newPassword': newPassword,
    });
    return json['accepted'] == true || json.isEmpty;
  }

  Future<List<Map<String, dynamic>>> loginVerificationMethods() async => asList(
    await _send('GET', '/api/v1/security/login-verification'),
  ).map(asMap).toList();

  Future<PrimaryAuthenticationContext> primaryAuthentication() async =>
      PrimaryAuthenticationContext.fromJson(
        await get('/api/v1/security/login-verification/authentication'),
      );

  Future<Map<String, dynamic>> beginLoginMethod({
    required String method,
    required String currentPassword,
    required bool enabled,
    String? destination,
  }) => post('/api/v1/security/login-verification/$method/bind', {
    'currentPassword': currentPassword,
    'enabled': enabled,
    if (destination != null && destination.trim().isNotEmpty)
      'destination': destination.trim(),
  });

  Future<void> confirmLoginMethod({
    required String method,
    required String currentPassword,
    required String challengeToken,
    String? emailCode,
    String? phoneCode,
    String? totpCode,
  }) async {
    await post('/api/v1/security/login-verification/$method/confirm', {
      'currentPassword': currentPassword,
      'codes': {
        'challengeToken': challengeToken,
        if (emailCode != null && emailCode.isNotEmpty) 'emailCode': emailCode,
        if (phoneCode != null && phoneCode.isNotEmpty) 'phoneCode': phoneCode,
        if (totpCode != null && totpCode.isNotEmpty) 'totpCode': totpCode,
      },
    });
  }

  Future<Map<String, dynamic>> userSessions({String? cursor}) => get(
    '/api/v1/security/sessions',
    query: {'active': 'true', 'limit': '100', 'cursor': ?cursor},
  );

  Future<Map<String, dynamic>> loginHistory({String? cursor}) => get(
    '/api/v1/security/login-history',
    query: {'limit': '100', 'cursor': ?cursor},
  );

  Future<void> revokeUserSession(String sessionId) async {
    await post(
      '/api/v1/security/sessions/${Uri.encodeComponent(sessionId)}/revoke',
      const {},
    );
  }

  Future<void> revokeOtherSessions() async {
    await post('/api/v1/security/sessions/revoke-all', const {});
  }

  Future<List<Map<String, dynamic>>> devices() async => asList(
    await _send('GET', '/api/v1/security/devices'),
  ).map(asMap).toList();

  Future<void> revokeDevice(String deviceId) async {
    await post(
      '/api/v1/security/devices/${Uri.encodeComponent(deviceId)}/revoke',
      const {},
    );
  }

  Future<void> setDeviceBlocked(
    String deviceId,
    bool blocked,
    String emailCode,
    String totpCode,
  ) async {
    await post(
      '/api/v1/security/devices/${Uri.encodeComponent(deviceId)}/${blocked ? 'block' : 'unblock'}',
      {'emailCode': emailCode, 'totpCode': totpCode},
    );
  }

  Future<List<Map<String, dynamic>>> loginIps() async =>
      asList(await _send('GET', '/api/v1/security/ips')).map(asMap).toList();

  Future<void> setIpBlocked(
    String ipAddress,
    bool blocked,
    String emailCode,
    String totpCode,
  ) async {
    await post('/api/v1/security/ips/${blocked ? 'block' : 'unblock'}', {
      'ipAddress': ipAddress,
      'emailCode': emailCode,
      'totpCode': totpCode,
    });
  }

  Future<Map<String, String>> assetScales() async {
    final result = await get('/api/v1/instruments/asset-scales');
    return result.map((key, value) => MapEntry(key.toUpperCase(), '$value'));
  }

  Future<({int takerFeeRatePpm, int marketMaxSlippagePpm})> spotOrderTerms(
    int userId,
    Instrument instrument,
  ) async {
    if (!instrument.isSpot || instrument.changeId == null) {
      throw const FormatException('下单资料未就绪');
    }
    return _tradingOrderTerms(userId, instrument);
  }

  Future<({int takerFeeRatePpm, int marketMaxSlippagePpm})> optionOrderTerms(
    int userId,
    Instrument instrument,
  ) async {
    if (!instrument.isOption || instrument.changeId == null) {
      throw const FormatException('下单资料未就绪');
    }
    return _tradingOrderTerms(userId, instrument);
  }

  Future<({int takerFeeRatePpm, int marketMaxSlippagePpm})> _tradingOrderTerms(
    int userId,
    Instrument instrument,
  ) async {
    final line = instrument.mode.productLine;
    final results = await Future.wait([
      get(
        '/api/v1/trading/fees/effective',
        userId: userId,
        productLine: line,
        query: {'instrumentId': instrument.instrumentId, 'productLine': line},
      ),
      get(
        '/api/v1/trading/orders/price-protection',
        userId: userId,
        productLine: line,
      ),
    ]);
    final fee = int.tryParse('${results[0]['takerFeeRatePpm']}');
    final slip = int.tryParse('${results[1]['marketMaxSlippagePpm']}');
    if (results[0]['productLine'] != line ||
        asString(results[0]['instrumentId']) != instrument.instrumentId ||
        asInt(results[0]['userId']) != userId ||
        asInt(results[0]['changeId']) != instrument.changeId ||
        results[1]['productLine'] != line ||
        fee == null ||
        fee.abs() > 1000000 ||
        slip == null ||
        slip < 0 ||
        slip >= 1000000) {
      throw const FormatException('下单资料不匹配，请刷新后重试');
    }
    return (takerFeeRatePpm: fee, marketMaxSlippagePpm: slip);
  }

  Future<OptionReference> optionReference(Instrument instrument) async {
    if (!instrument.isOption) throw const FormatException('期权产品线不匹配');
    final quote = OptionReference.fromJson(
      await get(
        '/api/v1/candlestick/options/quote',
        query: {'instrumentId': instrument.instrumentId},
        productLine: 'OPTION',
      ),
    );
    if (!quote.matches(instrument)) {
      throw const FormatException('期权参考报价已过期或合约不匹配');
    }
    return quote;
  }

  Future<AccountRecordPage> accountRecords({
    required String category,
    required int userId,
    required ProductMode product,
    String asset = '',
    String referenceType = '',
    String instrumentId = '',
    String status = '',
    DateTime? from,
    DateTime? to,
    String? cursor,
  }) async {
    if (category == 'external-transfer') {
      final pages = await Future.wait(
        ['deposit', 'withdrawal'].map(
          (kind) => accountRecords(
            category: kind,
            userId: userId,
            product: product,
            asset: asset,
          ),
        ),
      );
      final rows = [
        for (var i = 0; i < pages.length; i++)
          ...pages[i].rows.map(
            (row) => {
              ...row,
              'referenceType': i == 0 ? 'DEPOSIT' : 'WITHDRAWAL',
            },
          ),
      ];
      int time(Map<String, dynamic> row) =>
          DateTime.tryParse(
            asString(row['createdAt'] ?? row['updatedAt']),
          )?.millisecondsSinceEpoch ??
          0;
      rows.sort((left, right) => time(right).compareTo(time(left)));
      return AccountRecordPage(rows, null, false);
    }
    final query = <String, String>{
      'limit': '100',
      if (asset.trim().isNotEmpty) 'asset': asset.trim().toUpperCase(),
      if (referenceType.trim().isNotEmpty)
        'referenceType': referenceType.trim().toUpperCase(),
      if (status.trim().isNotEmpty) 'status': status.trim().toUpperCase(),
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
    };
    late String path, key;
    String? line;
    switch (category) {
      case 'funding-ledger':
        path = '/api/v1/accounts/ledger';
        key = 'entries';
      case 'option-exercise':
        if (!product.isOption) throw const FormatException('期权流水产品线不匹配');
        query['referenceType'] = 'OPTION_EXERCISE';
        continue productLedger;
      case 'delivery-ledger':
        if (product != ProductMode.linearDelivery &&
            product != ProductMode.inverseDelivery) {
          throw const FormatException('交割流水产品线不匹配');
        }
        query['referenceType'] = 'DELIVERY_SETTLEMENT';
        continue productLedger;
      productLedger:
      case 'product-ledger':
        path = '/api/v1/accounts/product-ledger';
        key = 'entries';
        query['accountType'] = product.accountType;
        line = product.productLine;
      case 'transfer':
        path = '/api/v1/accounts/transfers';
        key = 'transfers';
        query['accountType'] = product.accountType;
        line = product.productLine;
      case 'deposit':
        path = '/api/v1/wallet/deposits';
        key = 'deposits';
        query['limit'] = '50';
      case 'withdrawal':
        path = '/api/v1/wallet/withdrawals';
        key = 'withdrawals';
        query['limit'] = '50';
      case 'funding-payment':
        path = '/api/v1/funding/payments';
        key = 'payments';
        query['userId'] = '$userId';
        line = product.productLine;
        if (instrumentId.isNotEmpty) query['instrumentId'] = instrumentId;
      case 'trade':
        path = '/api/v1/trading/orders/trades';
        key = 'trades';
        query['userId'] = '$userId';
        line = product.productLine;
        if (instrumentId.isNotEmpty) query['instrumentId'] = instrumentId;
        if (from != null) query['startTime'] = '${from.millisecondsSinceEpoch}';
        if (to != null) query['endTime'] = '${to.millisecondsSinceEpoch}';
      case 'order':
        path = '/api/v1/trading/orders/history';
        key = 'orders';
        query['userId'] = '$userId';
        line = product.productLine;
        if (instrumentId.isNotEmpty) query['instrumentId'] = instrumentId;
        if (from != null) query['startTime'] = '${from.millisecondsSinceEpoch}';
        if (to != null) query['endTime'] = '${to.millisecondsSinceEpoch}';
      default:
        throw const FormatException('暂不支持该记录类型');
    }
    final response = await _send(
      'GET',
      path,
      query: query,
      userId: userId,
      productLine: line,
    );
    if (category == 'trade') {
      final page = asMap(response);
      final trades = asList(page['trades']);
      final next = asString(page['nextCursor']).trim();
      bool positive(Object? value) => (int.tryParse('$value') ?? 0) > 0;
      if (int.tryParse('${page['userId']}') != userId ||
          page['productLine'] != line ||
          page['trades'] is! List ||
          page['count'] != trades.length ||
          page['hasMore'] is! bool ||
          (page['hasMore'] == true && (next.isEmpty || next == cursor)) ||
          trades.any((raw) {
            final fill = asMap(raw);
            final fee = int.tryParse('${fill['feeRatePpm']}');
            return !asString(fill['tradeId']).startsWith('$line:') ||
                fill['productLine'] != line ||
                !positive(fill['instrumentId']) ||
                (instrumentId.isNotEmpty &&
                    asString(fill['instrumentId']) != instrumentId) ||
                !positive(fill['orderId']) ||
                !positive(fill['priceTicks']) ||
                !positive(fill['quantitySteps']) ||
                !['BUY', 'SELL'].contains(fill['side']) ||
                !['MAKER', 'TAKER'].contains(fill['liquidityRole']) ||
                !['NET', 'LONG', 'SHORT'].contains(fill['positionSide']) ||
                fee == null ||
                fee.abs() > 1000000 ||
                DateTime.tryParse(asString(fill['eventTime'])) == null;
          })) {
        throw const FormatException('成交记录身份、内容或分页资料不匹配');
      }
    }
    if (category == 'order') {
      final page = asMap(response);
      final orders = asList(page['orders']);
      final next = page['nextCursor'];
      bool integer(Object? value, {bool positive = false}) {
        final n = BigInt.tryParse('$value');
        return n != null &&
            n >= (positive ? BigInt.one : BigInt.zero) &&
            n <= BigInt.parse('9223372036854775807');
      }

      if (page['orders'] is! List ||
          page['count'] != orders.length ||
          page['limit'] is! int ||
          (page['limit'] as int) < orders.length ||
          (page['limit'] as int) < 1 ||
          (page['limit'] as int) > 1000 ||
          page['sort'] != 'updatedAt.desc' ||
          page['hasMore'] is! bool ||
          (page['hasMore'] == true
              ? next is! String || next.trim().isEmpty || next == cursor
              : next != null) ||
          orders.any((raw) {
            final order = asMap(raw);
            final average = order['averagePriceTicks'];
            return asString(order['userId']) != '$userId' ||
                !integer(order['orderId'], positive: true) ||
                !integer(order['instrumentId'], positive: true) ||
                (instrumentId.isNotEmpty &&
                    asString(order['instrumentId']) != instrumentId) ||
                (status.trim().isNotEmpty &&
                    order['status'] != status.trim().toUpperCase()) ||
                !['BUY', 'SELL'].contains(order['side']) ||
                !['LIMIT', 'MARKET'].contains(order['orderType']) ||
                !['REJECTED', 'CANCELED', 'FILLED'].contains(order['status']) ||
                !integer(order['priceTicks']) ||
                !integer(order['quantitySteps'], positive: true) ||
                !integer(order['executedQuantitySteps']) ||
                !integer(order['remainingQuantitySteps']) ||
                BigInt.parse('${order['executedQuantitySteps']}') >
                    BigInt.parse('${order['quantitySteps']}') ||
                BigInt.parse('${order['remainingQuantitySteps']}') >
                    BigInt.parse('${order['quantitySteps']}') ||
                int.tryParse('${order['cumulativeFeeUnits']}') == null ||
                (average != null &&
                    (average is! String ||
                        !RegExp(r'^\d+(?:\.\d+)?$').hasMatch(average))) ||
                DateTime.tryParse(asString(order['createdAt'])) == null ||
                DateTime.tryParse(asString(order['updatedAt'])) == null;
          })) {
        throw const FormatException('历史委托身份、内容或分页资料不匹配');
      }
    }
    return AccountRecordPage.fromJson(response, key);
  }

  Future<List<Map<String, dynamic>>> kycCountries() async => asList(
    await _send('GET', '/api/v1/compliance/countries'),
  ).map(asMap).toList();

  Future<void> deleteKycDocument(int id) async {
    await _send('DELETE', '/api/v1/compliance/kyc/documents/$id');
  }

  Future<Map<String, dynamic>> mfaStatus() => get('/api/v1/security/mfa');

  Future<Map<String, dynamic>> enrollMfa(String currentPassword) =>
      post('/api/v1/security/mfa/enroll', {'currentPassword': currentPassword});

  Future<Map<String, dynamic>> confirmMfa({
    required String challengeToken,
    required String currentPassword,
    String? emailCode,
    String? phoneCode,
    required String totpCode,
  }) => post('/api/v1/security/mfa/confirm', {
    'currentPassword': currentPassword,
    'codes': {
      'challengeToken': challengeToken,
      if (emailCode != null && emailCode.isNotEmpty) 'emailCode': emailCode,
      if (phoneCode != null && phoneCode.isNotEmpty) 'phoneCode': phoneCode,
      'totpCode': totpCode,
    },
  });

  Future<Map<String, dynamic>> beginMfaDisable(String currentPassword) => post(
    '/api/v1/security/mfa/disable',
    {'currentPassword': currentPassword},
  );

  Future<Map<String, dynamic>> confirmMfaDisable({
    required String challengeToken,
    required String currentPassword,
    String? emailCode,
    String? phoneCode,
    required String totpCode,
  }) => post('/api/v1/security/mfa/disable/confirm', {
    'currentPassword': currentPassword,
    'codes': {
      'challengeToken': challengeToken,
      if (emailCode != null && emailCode.isNotEmpty) 'emailCode': emailCode,
      if (phoneCode != null && phoneCode.isNotEmpty) 'phoneCode': phoneCode,
      'totpCode': totpCode,
    },
  });

  Future<Map<String, dynamic>> mfaRecoveryStatus() =>
      get('/api/v1/security/mfa/recovery');

  Future<Map<String, dynamic>> issueMfaRecoveryChallenge(
    String currentPassword,
  ) => post('/api/v1/security/mfa/recovery/challenge', {
    'currentPassword': currentPassword,
  });

  Future<Map<String, dynamic>> submitMfaRecovery({
    required int challengeId,
    required String currentPassword,
    required String code,
    required String reason,
  }) => post('/api/v1/security/mfa/recovery', {
    'challengeId': challengeId,
    'currentPassword': currentPassword,
    'code': code,
    'reason': reason,
  });

  Future<List<Map<String, dynamic>>> securityScenes() async {
    final response = await _send('GET', '/api/v1/security/scenes');
    return asList(response).map(asMap).toList();
  }

  Future<Map<String, dynamic>> updateSecurityScene(
    String sceneCode,
    bool enabled, {
    String? emailCode,
    String? totpCode,
  }) {
    return _sendMap(
      'PUT',
      '/api/v1/security/scenes/$sceneCode',
      body: {
        'enabled': enabled,
        if (emailCode != null && emailCode.isNotEmpty) 'emailCode': emailCode,
        if (totpCode != null && totpCode.isNotEmpty) 'totpCode': totpCode,
      },
    );
  }

  Future<Map<String, dynamic>> issueSecurityChallenge(String sceneCode) {
    return post('/api/v1/security/verification/challenge', {
      'sceneCode': sceneCode,
    });
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    String? emailCode,
    String? totpCode,
  }) async {
    await post('/api/v1/security/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
      if (emailCode != null && emailCode.trim().isNotEmpty)
        'emailCode': emailCode.trim(),
      if (totpCode != null && totpCode.trim().isNotEmpty)
        'totpCode': totpCode.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> apiKeys() async {
    final response = await _send('GET', '/api/v1/security/api-keys');
    return asList(response).map(asMap).toList();
  }

  Future<Map<String, dynamic>> createApiKey({
    required String label,
    required List<String> permissions,
    List<String> ipAllowlist = const [],
    required String emailCode,
    required String totpCode,
  }) {
    return post(
      '/api/v1/security/api-keys',
      {'label': label, 'permissions': permissions, 'ipAllowlist': ipAllowlist},
      headers: {
        'X-Security-Email-Code': emailCode,
        'X-Security-TOTP-Code': totpCode,
      },
    );
  }

  Future<void> updateApiKey({
    required String apiKey,
    required String label,
    required List<String> permissions,
    required List<String> ipAllowlist,
    required String emailCode,
    required String totpCode,
  }) async {
    await _sendMap(
      'PATCH',
      '/api/v1/security/api-keys',
      body: {
        'apiKey': apiKey,
        'label': label,
        'permissions': permissions,
        'ipAllowlist': ipAllowlist,
      },
      headers: {
        'X-Security-Email-Code': emailCode,
        'X-Security-TOTP-Code': totpCode,
      },
    );
  }

  Future<void> revokeApiKey({
    required String apiKey,
    required String emailCode,
    required String totpCode,
  }) async {
    await _sendMap(
      'DELETE',
      '/api/v1/security/api-keys',
      body: {'apiKey': apiKey},
      headers: {
        'X-Security-Email-Code': emailCode,
        'X-Security-TOTP-Code': totpCode,
      },
    );
  }

  Future<Map<String, dynamic>> kycStatus() async {
    final response = await _send('GET', '/api/v1/compliance/kyc');
    if (response == null || (response is Map && response.isEmpty)) return {};
    final profile = asMap(response);
    if (!kycStatuses.contains(profile['status']) ||
        parseInt64(profile['userId']) != _sessionUserId ||
        (profile['expiresAt'] != null &&
            DateTime.tryParse('${profile['expiresAt']}') == null)) {
      throw const FormatException('身份认证资料无效，请刷新重试');
    }
    return profile;
  }

  Future<Map<String, dynamic>> announcements({
    required String locale,
    required String productLine,
    required String platform,
    required String placement,
    int offset = 0,
    int limit = 50,
  }) {
    return get(
      '/api/v1/announcements',
      query: {
        'locale': locale,
        'productLine': productLine,
        'platform': platform,
        'placement': placement,
        'offset': '$offset',
        'limit': '$limit',
      },
    );
  }

  Future<Map<String, dynamic>> announcementDetail({
    required int announcementId,
    required String locale,
    required String productLine,
    required String platform,
    required String placement,
  }) {
    return get(
      '/api/v1/announcements/$announcementId',
      query: {
        'locale': locale,
        'productLine': productLine,
        'platform': platform,
        'placement': placement,
      },
    );
  }

  Future<Map<String, dynamic>> markAnnouncementRead({
    required int announcementId,
    required String productLine,
    required String platform,
    required String placement,
  }) {
    final query = Uri(
      queryParameters: {
        'productLine': productLine,
        'platform': platform,
        'placement': placement,
      },
    ).query;
    return post('/api/v1/announcements/$announcementId/read?$query', const {});
  }

  Future<Map<String, dynamic>> markAllAnnouncementsRead({
    required String productLine,
    required String platform,
    String placement = 'CENTER',
  }) {
    final query = Uri(
      queryParameters: {
        'productLine': productLine,
        'platform': platform,
        'placement': placement,
      },
    ).query;
    return post('/api/v1/announcements/read-all?$query', const {});
  }

  Future<List<Map<String, dynamic>>> kycDocuments() async {
    final response = await _send('GET', '/api/v1/compliance/kyc/documents');
    return asList(response).map(asMap).toList();
  }

  Future<Uint8List> downloadKycDocument(int id) => _withRequest((scope) async {
    final originalToken = _accessToken;
    final originalUser = _sessionUserId;
    final originalOperatingUser = _operatingUserId;
    Future<Uint8List> read() async {
      final token = _accessToken;
      final uri = Uri.parse(
        config.gatewayBaseUrl,
      ).replace(path: '/api/v1/compliance/kyc/documents/$id');
      final request = await scope.open(_httpClient.getUrl(uri));
      if (token != _accessToken) {
        throw ApiException(401, '登录账户已变化，未发送请求');
      }
      if (token != null) request.headers.set('Authorization', 'Bearer $token');
      final response = await request.close();
      final success = response.statusCode >= 200 && response.statusCode < 300;
      final bytes = await scope.read(
        response,
        maxBytes: success ? maxDownloadBytes : maxResponseBytes,
      );
      if (!success) {
        throw ApiException.response(response, utf8.decode(bytes));
      }
      return bytes;
    }

    try {
      return await read();
    } on ApiException catch (error) {
      await _expireIfRejected(
        error,
        originalToken,
        originalUser,
        originalOperatingUser,
      );
      rethrow;
    }
  });

  Future<Map<String, dynamic>> uploadKycDocument({
    required String documentType,
    required String fileName,
    required List<int> bytes,
  }) => _withRequest((scope) async {
    final token = _accessToken;
    final uri = Uri.parse(
      config.gatewayBaseUrl,
    ).replace(path: '/api/v1/compliance/kyc/documents');
    final boundary = 'surprising-${DateTime.now().microsecondsSinceEpoch}';
    final request = await scope.open(_httpClient.openUrl('POST', uri));
    if (token != _accessToken) {
      throw ApiException(401, '登录账户已变化，未上传文件');
    }
    request.headers.contentType = ContentType(
      'multipart',
      'form-data',
      parameters: {'boundary': boundary},
    );
    if (token != null) request.headers.set('Authorization', 'Bearer $token');
    request.write('--$boundary\r\n');
    request.write(
      'Content-Disposition: form-data; name="documentType"\r\n\r\n',
    );
    request.write(documentType);
    request.write('\r\n--$boundary\r\n');
    request.write(
      'Content-Disposition: form-data; name="file"; filename="${_safeFileName(fileName)}"\r\n',
    );
    request.write('Content-Type: ${_kycContentType(fileName)}\r\n\r\n');
    request.add(bytes);
    request.write('\r\n--$boundary--\r\n');
    final response = await request.close();
    final payload = utf8.decode(
      await scope.read(response, maxBytes: maxResponseBytes),
    );
    scope.checkActive();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.response(
        response,
        payload.isEmpty ? response.reasonPhrase : payload,
      );
    }
    final decoded = payload.isEmpty ? <String, dynamic>{} : jsonDecode(payload);
    scope.checkActive();
    return asMap(decoded);
  }, timeout: uploadTimeout);

  Future<Map<String, dynamic>> submitKyc({
    required String applicantType,
    required String kycLevel,
    required String country,
    required String documentType,
    required String provider,
    required String providerReference,
    required String faceVerificationStatus,
    required List<int> documentIds,
    String? documentExpiresOn,
    String? documentIssuedOn,
    String? addressIssuedOn,
  }) {
    return post('/api/v1/compliance/kyc', {
      'applicantType': applicantType,
      'kycLevel': kycLevel,
      'country': country,
      'documentType': documentType,
      'provider': provider,
      if (providerReference.trim().isNotEmpty)
        'providerReference': providerReference.trim(),
      'faceVerificationStatus': faceVerificationStatus,
      'documentIds': documentIds,
      'documentExpiresOn': documentExpiresOn,
      'documentIssuedOn': documentIssuedOn,
      'addressIssuedOn': addressIssuedOn,
    });
  }

  Future<Map<String, dynamic>> kycProvider() =>
      get('/api/v1/compliance/kyc/provider');

  Future<Map<String, dynamic>> completeKycSimulation(String decision) => post(
    '/api/v1/compliance/kyc/simulation/complete',
    {'decision': decision},
  );

  Future<Map<String, dynamic>> refreshKycSession() =>
      post('/api/v1/compliance/kyc/session/refresh', const {});

  // AppState publishes a complete, validated catalog after all required requests finish.
  /// Explicitly disabled products are different from enabled services that are offline.
  Future<Set<ProductMode>> disabledProducts() async {
    final runtime = await get('/api/v1/runtime');
    final disabled = runtime['disabledProductLines'];
    if (disabled is! List) throw const FormatException('产品线状态尚未同步');
    final result = <ProductMode>{};
    for (final value in disabled) {
      final mode = ProductMode.values
          .where((p) => p.productLine == value)
          .firstOrNull;
      if (mode == null || !result.add(mode)) {
        throw const FormatException('产品线状态无效');
      }
    }
    return result;
  }

  Future<List<Instrument>> instruments() =>
      _loadInstruments({'status': 'TRADING'});

  /// Visible lifecycle states remain selectable for existing expiring positions and orders.
  Future<List<Instrument>> expiringInstruments(ProductMode product) async {
    if (!product.isExpiring) throw const FormatException('到期合约目录产品线不匹配');
    final loaded = await _loadInstruments({'productLine': product.productLine});
    if (loaded.any((i) => i.mode != product)) {
      throw const FormatException('到期合约目录产品线不匹配');
    }
    return loaded;
  }

  /// Read historical metadata by identity without adding ended contracts to the default catalog.
  Future<Instrument> instrumentLatest(String id, ProductMode product) async {
    final scales = await assetScales();
    final raw = await get(
      '/api/v1/instruments/latest',
      query: {'instrumentId': id, 'productLine': product.productLine},
      productLine: product.productLine,
    );
    final instrument = Instrument.fromJson({
      ...raw,
      'baseScaleUnits': scales[asString(raw['baseAsset']).toUpperCase()],
      'quoteScaleUnits': scales[asString(raw['quoteAsset']).toUpperCase()],
      'settleScaleUnits': scales[asString(raw['settleAsset']).toUpperCase()],
    });
    if (instrument.instrumentId != id || instrument.mode != product) {
      throw const FormatException('合约资料产品线不匹配');
    }
    return instrument;
  }

  Future<List<Instrument>> _loadInstruments(Map<String, String> filters) async {
    final scales = await assetScales();
    final loaded = <String, Instrument>{};
    final cursors = <String>{};
    String? cursor;
    while (true) {
      final json = await get(
        '/api/v1/instruments/list',
        query: {...filters, 'includeMarketSummary': 'true', 'cursor': ?cursor},
      );
      final rows = json['instruments'] ?? json['items'];
      if (rows is! List || rows.any((row) => row is! Map<String, dynamic>)) {
        throw const FormatException('合约目录结构无效');
      }
      for (final row in rows) {
        final raw = row as Map<String, dynamic>;
        final instrument = Instrument.fromJson({
          ...raw,
          'baseScaleUnits': scales[asString(raw['baseAsset']).toUpperCase()],
          'quoteScaleUnits': scales[asString(raw['quoteAsset']).toUpperCase()],
          'settleScaleUnits':
              scales[asString(raw['settleAsset']).toUpperCase()],
        });
        if (instrument.instrumentId.isEmpty ||
            instrument.symbol.isEmpty ||
            (filters['productLine'] != null &&
                filters['productLine'] != instrument.mode.productLine)) {
          throw const FormatException('合约目录身份或产品线无效');
        }
        final key = '${instrument.mode.productLine}:${instrument.instrumentId}';
        if (loaded.containsKey(key)) {
          throw const FormatException('合约目录包含重复身份');
        }
        loaded[key] = instrument;
      }
      if (!asBool(json['hasMore'])) break;
      cursor = asString(json['nextCursor']);
      if (cursor.isEmpty || !cursors.add(cursor)) {
        throw const FormatException('合约列表分页游标无效');
      }
    }
    return loaded.values.toList();
  }

  Future<List<Map<String, dynamic>>> recentTrades(
    String symbol, {
    String? productLine,
  }) async {
    final json = await get(
      '/api/v1/candlestick/trades/recent',
      query: {'symbol': symbol, 'limit': '50'},
      productLine: productLine,
    );
    return asList(json['trades']).map(asMap).toList();
  }

  // Domain widgets retain display symbols; the current wire contract uses IDs.
  Object? normalizeInstruments(Object? value, String? productLine) {
    if (value is List) {
      return value.map((v) => normalizeInstruments(v, productLine)).toList();
    }
    if (value is! Map) return value;
    final row = Map<String, dynamic>.from(value);
    final product = asString(row['productLine'], fallback: productLine ?? '');
    final id = asString(row['instrumentId']);
    final instrument = instrumentCatalog
        .where(
          (i) =>
              i.instrumentId == id &&
              id.isNotEmpty &&
              (product.isEmpty || i.mode.productLine == product),
        )
        .firstOrNull;
    return {
      for (final entry in row.entries)
        entry.key: normalizeInstruments(entry.value, product),
      if (instrument != null && !row.containsKey('symbol'))
        'symbol': instrument.symbol,
    };
  }

  Future<OrderBook> orderBook(
    String symbol, {
    int depth = 50,
    String? productLine,
  }) async {
    final json = await get(
      '/api/v1/trading/market/orderbook',
      query: {'symbol': symbol, 'depth': '$depth'},
      productLine: productLine,
    );
    return OrderBook.fromJson(json);
  }

  Future<List<Candle>> candles(
    String symbol,
    String period, {
    String? productLine,
  }) async {
    final end = DateTime.now().toUtc();
    final interval = switch (period) {
      '1m' => const Duration(minutes: 1),
      '5m' => const Duration(minutes: 5),
      '15m' => const Duration(minutes: 15),
      '1h' => const Duration(hours: 1),
      '4h' => const Duration(hours: 4),
      _ => throw ArgumentError.value(
        period,
        'period',
        'Unsupported candle period',
      ),
    };
    final start = end.subtract(interval * 300);
    final json = await get(
      '/api/v1/candlestick/candles',
      query: {
        'symbol': symbol,
        'period': period,
        'startTime': start.toIso8601String(),
        'endTime': end.toIso8601String(),
        'limit': '300',
      },
      productLine: productLine,
    );
    return asList(
      json['candles'],
    ).map((item) => Candle.fromJson(asMap(item))).toList();
  }

  Future<double> exchangeRateConversion({
    required String fromCurrency,
    required String toCurrency,
  }) async {
    final json = await get(
      '/api/v1/price/fx/convert',
      query: {
        'amount': '1',
        'fromCurrency': fromCurrency,
        'toCurrency': toCurrency,
      },
    );
    final convertedAmount = asDouble(json['convertedAmount']);
    if (!convertedAmount.isFinite || convertedAmount <= 0) {
      throw const FormatException('估值汇率不可用');
    }
    return convertedAmount;
  }

  Future<Map<String, dynamic>> latestFundingRate(
    String instrumentId, {
    required String productLine,
  }) => get(
    '/api/v1/funding/rates/latest',
    query: {'instrumentId': instrumentId, 'productLine': productLine},
    productLine: productLine,
  );

  Future<List<ProductBalance>> productBalances(
    int userId, {
    String? accountType,
    String? productLine,
  }) async {
    final query = {'userId': '$userId'};
    if (accountType != null) query['accountType'] = accountType;
    final scales = await assetScales();
    final json = await get(
      '/api/v1/accounts/product-balances',
      query: query,
      productLine: productLine,
    );
    return asList(json['balances']).map((item) {
      final row = asMap(item);
      return ProductBalance.fromJson(
        row,
        scaleUnits: int.tryParse(
          scales[asString(row['asset']).toUpperCase()] ?? '',
        ),
      );
    }).toList();
  }

  Future<Map<String, dynamic>> leverageSetting(
    int userId,
    Instrument instrument,
    String marginMode,
  ) => get(
    '/api/v1/trading/leverage/settings',
    query: {
      'userId': '$userId',
      'instrumentId': instrument.instrumentId,
      'productLine': instrument.mode.productLine,
      'marginMode': marginMode,
    },
    productLine: instrument.mode.productLine,
  );

  Future<Map<String, dynamic>> updateLeverage(
    int userId,
    Instrument instrument,
    String marginMode,
    int leveragePpm,
  ) => post(
    '/api/v1/trading/leverage/settings',
    {
      'userId': userId,
      'instrumentId': instrument.instrumentId,
      'productLine': instrument.mode.productLine,
      'marginMode': marginMode,
      'leveragePpm': leveragePpm,
      'reason': 'mobile trading ticket',
    },
    productLine: instrument.mode.productLine,
  );

  Future<List<Position>> positions(int userId, {String? productLine}) async {
    final json = await get(
      '/api/v1/accounts/positions',
      query: {'userId': '$userId'},
      productLine: productLine,
    );
    return asList(
      json['positions'],
    ).map((item) => Position.fromJson(asMap(item))).toList();
  }

  Future<String> positionMode(int userId, {String? productLine}) async {
    final json = await get(
      '/api/v1/accounts/position-mode',
      query: {'userId': '$userId'},
      userId: userId,
      productLine: productLine,
    );
    return asString(json['positionMode'], fallback: 'ONE_WAY');
  }

  Future<String> updatePositionMode(
    int userId,
    String positionMode, {
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/accounts/position-mode',
      {
        'userId': userId,
        if (productLine != null && productLine.isNotEmpty)
          'productLine': productLine,
        'positionMode': positionMode,
      },
      userId: userId,
      productLine: productLine,
    );
    return asString(json['positionMode'], fallback: positionMode);
  }

  Future<OpenOrdersPage> openOrders(
    int userId, {
    String? symbol,
    String? productLine,
    String? cursor,
    int limit = 100,
  }) async {
    final query = {'userId': '$userId', 'limit': '$limit'};
    if (symbol != null) query['symbol'] = symbol;
    if (cursor != null && cursor.isNotEmpty) query['cursor'] = cursor;
    final json = await get(
      '/api/v1/trading/orders/open',
      query: query,
      productLine: productLine,
    );
    final nextCursor = asString(json['nextCursor']).trim();
    return OpenOrdersPage(
      orders: asList(
        json['orders'],
      ).map((item) => OrderModel.fromJson(asMap(item))).toList(),
      nextCursor: nextCursor.isEmpty ? null : nextCursor,
      hasMore: asBool(json['hasMore']) && nextCursor.isNotEmpty,
      sort: asString(json['sort'], fallback: 'orderId.desc'),
      limit: asInt(json['limit'], fallback: limit),
    );
  }

  Future<Map<String, dynamic>> _sendOrderCommand({
    required String wsOp,
    required String restPath,
    required Map<String, dynamic> payload,
    required int userId,
    String? productLine,
  }) {
    final rt = tradingRealtime;
    if (rt != null &&
        productLine != null &&
        productLine.isNotEmpty &&
        rt.isTradingReadyForUser(userId)) {
      return rt.sendTradingCommand(
        op: wsOp,
        productLine: productLine,
        userId: userId,
        data: payload,
      );
    }
    return post(restPath, payload, userId: userId, productLine: productLine);
  }

  Future<OrderModel> placeOrder({
    required int userId,
    required String symbol,
    required String side,
    required String orderType,
    required String timeInForce,
    required int priceTicks,
    required int quantitySteps,
    required String marginMode,
    required String positionSide,
    required bool reduceOnly,
    required bool postOnly,
    String? bboPriceMode,
    String? productLine,
    String? clientOrderId,
    int? takeProfitPriceTicks,
    int? stopLossPriceTicks,
    String? tpSlPriceSource,
    String? stpMode,
    int? expireTimeEpochMs,
    String? pegPriceType,
  }) async {
    final payload = _orderPayload(
      userId: userId,
      symbol: symbol,
      side: side,
      orderType: orderType,
      timeInForce: timeInForce,
      priceTicks: priceTicks,
      quantitySteps: quantitySteps,
      marginMode: marginMode,
      positionSide: positionSide,
      reduceOnly: reduceOnly,
      postOnly: postOnly,
      bboPriceMode: bboPriceMode,
      clientOrderId: clientOrderId,
      takeProfitPriceTicks: takeProfitPriceTicks,
      stopLossPriceTicks: stopLossPriceTicks,
      tpSlPriceSource: tpSlPriceSource,
      stpMode: stpMode,
      expireTimeEpochMs: expireTimeEpochMs,
      pegPriceType: pegPriceType,
    );
    final json = await _sendOrderCommand(
      wsOp: 'order.place',
      restPath: '/api/v1/trading/orders',
      payload: payload,
      userId: userId,
      productLine: productLine,
    );
    return OrderModel.fromJson(json);
  }

  Future<TestOrderResult> testOrder({
    required int userId,
    required String symbol,
    required String side,
    required String orderType,
    required String timeInForce,
    required int priceTicks,
    required int quantitySteps,
    required String marginMode,
    required String positionSide,
    required bool reduceOnly,
    required bool postOnly,
    String? bboPriceMode,
    String? productLine,
    int? takeProfitPriceTicks,
    int? stopLossPriceTicks,
    String? tpSlPriceSource,
    String? stpMode,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/test',
      _orderPayload(
        userId: userId,
        symbol: symbol,
        side: side,
        orderType: orderType,
        timeInForce: timeInForce,
        priceTicks: priceTicks,
        quantitySteps: quantitySteps,
        marginMode: marginMode,
        positionSide: positionSide,
        reduceOnly: reduceOnly,
        postOnly: postOnly,
        bboPriceMode: bboPriceMode,
        clientOrderId: 'app-test-${DateTime.now().microsecondsSinceEpoch}',
        takeProfitPriceTicks: takeProfitPriceTicks,
        stopLossPriceTicks: stopLossPriceTicks,
        tpSlPriceSource: tpSlPriceSource,
        stpMode: stpMode,
      ),
      userId: userId,
      productLine: productLine,
    );
    return TestOrderResult.fromJson(json);
  }

  Future<OrderBatchResult> placeOrderBatch(
    int userId,
    List<Map<String, dynamic>> orders, {
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/batch',
      {'orders': orders},
      userId: userId,
      productLine: productLine,
    );
    return OrderBatchResult.fromJson(json);
  }

  Future<AmendOrderResult> amendOrder({
    required int userId,
    required int orderId,
    int? priceTicks,
    int? quantitySteps,
    String? timeInForce,
    bool? postOnly,
    String? newClientOrderId,
    String? clientRequestId,
    String? productLine,
  }) async {
    final replacementKey =
        newClientOrderId ??
        'app-amend-$userId-${DateTime.now().microsecondsSinceEpoch}';
    final payload = <String, dynamic>{
      'userId': userId,
      'orderId': orderId,
      'newClientOrderId': replacementKey,
      'clientRequestId': clientRequestId ?? replacementKey,
    };
    if (priceTicks != null) {
      payload['priceTicks'] = priceTicks;
    }
    if (quantitySteps != null) {
      payload['quantitySteps'] = quantitySteps;
    }
    if (timeInForce != null) {
      payload['timeInForce'] = timeInForce;
    }
    if (postOnly != null) {
      payload['postOnly'] = postOnly;
    }
    final json = await _sendOrderCommand(
      wsOp: 'order.amend',
      restPath: '/api/v1/trading/orders/amend',
      payload: payload,
      userId: userId,
      productLine: productLine,
    );
    return AmendOrderResult.fromJson(json);
  }

  Future<AmendOrderBatchResult> amendOrderBatch(
    int userId,
    List<Map<String, dynamic>> orders, {
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/batch-amend',
      {'orders': orders},
      userId: userId,
      productLine: productLine,
    );
    return AmendOrderBatchResult.fromJson(json);
  }

  Future<OrderModel> cancelOrder(
    int userId,
    int orderId, {
    String? productLine,
  }) async {
    final json = await _sendOrderCommand(
      wsOp: 'order.cancel',
      restPath: '/api/v1/trading/orders/cancel',
      payload: {'userId': userId, 'orderId': orderId},
      userId: userId,
      productLine: productLine,
    );
    return OrderModel.fromJson(json);
  }

  Future<OrderBatchResult> cancelOrderBatch(
    int userId,
    List<int> orderIds, {
    String? productLine,
    String? batchKey,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/batch-cancel',
      {
        'batchKey':
            batchKey ??
            'app-cancel-batch-$userId-${DateTime.now().microsecondsSinceEpoch}',
        'orders': orderIds
            .map((orderId) => {'userId': userId, 'orderId': orderId})
            .toList(),
      },
      userId: userId,
      productLine: productLine,
    );
    return OrderBatchResult.fromCancellationJson(json);
  }

  Future<List<int>> cancellationPlan(int userId, {String? instrumentId}) async {
    final json = await get(
      '/api/v1/trading/orders/cancellation-plan',
      userId: userId,
      productLine: 'SPOT',
      query: {'userId': '$userId', 'instrumentId': ?instrumentId},
    );
    if (asInt(json['userId']) != userId ||
        json['productLine'] != 'SPOT' ||
        json['instrumentId'] != instrumentId ||
        json['orderIds'] is! List) {
      throw const FormatException('批量撤单范围不匹配');
    }
    final ids = asList(json['orderIds']).map(asInt).toList();
    if (ids.any((id) => id <= 0) || ids.toSet().length != ids.length) {
      throw const FormatException('批量撤单目标无效');
    }
    return ids;
  }

  Future<OrderBatchResult> cancelOpenOrders(
    int userId, {
    String? symbol,
    int limit = 1000,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/cancel-open',
      {
        'userId': userId,
        ...?symbol == null ? null : {'symbol': symbol},
        'limit': limit,
      },
      userId: userId,
      productLine: productLine,
    );
    return OrderBatchResult.fromJson(json);
  }

  Future<List<AlgoOrderModel>> openAlgoOrders(
    int userId, {
    String? symbol,
    String? productLine,
  }) async {
    final product = _algoProduct(productLine);
    final instrument = symbol == null
        ? null
        : instrumentCatalog
              .where(
                (i) =>
                    i.mode == product &&
                    i.symbol == symbol &&
                    i.instrumentId.isNotEmpty,
              )
              .firstOrNull;
    if (userId <= 0 || (symbol != null && instrument == null)) {
      throw const FormatException('算法单查询归属未就绪');
    }
    final query = {
      'userId': '$userId',
      'limit': '1000',
      if (instrument != null) 'instrumentId': instrument.instrumentId,
    };
    final json = await get(
      '/api/v1/trading/orders/algo/open',
      query: query,
      userId: userId,
      productLine: productLine,
    );
    if (json['orders'] is! List) throw const FormatException('算法单列表无效');
    final orders = asList(json['orders'])
        .map((item) => AlgoOrderModel.fromJson(asMap(item), product: product))
        .toList();
    if (int.tryParse('${json['count']}') != orders.length ||
        orders.length > 1000 ||
        orders.map((o) => o.algoOrderId).toSet().length != orders.length ||
        orders.any(
          (o) =>
              o.userId != userId ||
              !o.isOpen ||
              (instrument != null && o.instrumentId != instrument.instrumentId),
        )) {
      throw const FormatException('算法单列表归属或状态无效');
    }
    return orders;
  }

  ProductMode _algoProduct(String? productLine) =>
      ProductMode.values
          .where((p) => p.productLine == productLine)
          .firstOrNull ??
      (throw const FormatException('算法单产品线无效'));

  Future<AlgoOrderModel> placeAlgoOrder({
    required int userId,
    required String clientAlgoOrderId,
    required String symbol,
    required String algoType,
    required String side,
    required int priceTicks,
    required int quantitySteps,
    required int childQuantitySteps,
    int? intervalSeconds,
    required int durationSeconds,
    required String marginMode,
    required String positionSide,
    required bool reduceOnly,
    required bool postOnly,
    String? productLine,
  }) async {
    if (clientAlgoOrderId.isEmpty || clientAlgoOrderId.length > 64) {
      throw const FormatException('算法单请求身份无效');
    }
    final json = await post(
      '/api/v1/trading/orders/algo',
      {
        'userId': userId,
        'clientAlgoOrderId': clientAlgoOrderId,
        'symbol': symbol,
        'algoType': algoType,
        'side': side,
        'priceTicks': algoType == 'TWAP' && priceTicks <= 0 ? 0 : priceTicks,
        'quantitySteps': quantitySteps,
        'childQuantitySteps': childQuantitySteps,
        if (algoType == 'TWAP') 'intervalSeconds': intervalSeconds,
        'durationSeconds': durationSeconds,
        'marginMode': marginMode,
        'positionSide': positionSide,
        'reduceOnly': reduceOnly,
        if (algoType == 'ICEBERG') 'postOnly': postOnly,
      },
      userId: userId,
      productLine: productLine,
    );
    final order = AlgoOrderModel.fromJson(
      json,
      product: _algoProduct(productLine),
    );
    if (order.userId != userId) throw const FormatException('算法单账户不匹配');
    return order;
  }

  Future<AlgoOrderModel> cancelAlgoOrder(
    int userId,
    int algoOrderId, {
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/algo/cancel',
      {'userId': userId, 'algoOrderId': algoOrderId},
      userId: userId,
      productLine: productLine,
    );
    final order = AlgoOrderModel.fromJson(
      json,
      product: _algoProduct(productLine),
    );
    if (order.userId != userId || order.algoOrderId != algoOrderId) {
      throw const FormatException('算法单撤销目标不匹配');
    }
    return order;
  }

  Future<AlgoOrderBatchResult> cancelOpenAlgoOrders(
    int userId, {
    String? symbol,
    int limit = 1000,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/algo/cancel-open',
      {
        'userId': userId,
        ...?symbol == null ? null : {'symbol': symbol},
        'limit': limit,
      },
      userId: userId,
      productLine: productLine,
    );
    return AlgoOrderBatchResult.fromJson(
      json,
      product: _algoProduct(productLine),
    );
  }

  Future<CancelAllAfterResult> cancelAllAfter(
    int userId, {
    String? symbol,
    required int countdownMs,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/cancel-all-after',
      {
        'userId': userId,
        ...?symbol == null ? null : {'symbol': symbol},
        'countdownMs': countdownMs,
      },
      userId: userId,
      productLine: productLine,
    );
    return CancelAllAfterResult.fromJson(json);
  }

  Future<OrderModel> closePosition(
    int userId, {
    required String symbol,
    required String marginMode,
    required String positionSide,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/orders/close-position',
      {
        'userId': userId,
        'clientOrderId':
            'app-close-$userId-${DateTime.now().microsecondsSinceEpoch}',
        'symbol': symbol,
        'marginMode': marginMode,
        'positionSide': positionSide,
      },
      userId: userId,
      productLine: productLine,
    );
    return OrderModel.fromJson(json);
  }

  Future<Map<String, dynamic>> adjustPositionMargin({
    required int userId,
    required String instrumentId,
    required String productLine,
    required String marginMode,
    required String positionSide,
    required String amountUnits,
    required String referenceId,
    String reason = 'app position margin adjustment',
  }) {
    return post(
      '/api/v1/accounts/position-margin-adjustments',
      {
        'userId': userId,
        'instrumentId': instrumentId,
        'marginMode': marginMode,
        'positionSide': positionSide,
        'amountUnits': amountUnits,
        'referenceId': referenceId,
        'reason': reason,
      },
      productLine: productLine,
      headers: {'Idempotency-Key': referenceId},
    );
  }

  Future<List<Map<String, dynamic>>> orderBrackets({
    required String productLine,
  }) async {
    final result = await _send(
      'GET',
      '/api/v1/trading/orders/brackets',
      productLine: productLine,
    );
    return asList(result).map(asMap).toList();
  }

  Future<Map<String, dynamic>> updateOrderBracket({
    required int orderId,
    required int takeProfitPriceTicks,
    required int stopLossPriceTicks,
    required String tpSlPriceSource,
    required String productLine,
  }) async {
    return put(
      '/api/v1/trading/orders/$orderId/bracket',
      {
        'takeProfitPriceTicks': takeProfitPriceTicks,
        'stopLossPriceTicks': stopLossPriceTicks,
        'tpSlPriceSource': tpSlPriceSource,
      },
      productLine: productLine,
    );
  }

  Future<void> deleteOrderBracket({
    required int orderId,
    required String productLine,
  }) async {
    await _send(
      'DELETE',
      '/api/v1/trading/orders/$orderId/bracket',
      productLine: productLine,
    );
  }

  Future<List<TriggerOrderModel>> openTriggerOrders(
    int userId, {
    String? symbol,
    String? productLine,
  }) async {
    final query = {'userId': '$userId', 'limit': '100'};
    if (symbol != null) query['symbol'] = symbol;
    final json = await get(
      '/api/v1/trading/trigger-orders/open',
      query: query,
      userId: userId,
      productLine: productLine,
    );
    return asList(
      json['orders'] ?? json['items'],
    ).map((item) => TriggerOrderModel.fromJson(asMap(item))).toList();
  }

  Future<TriggerOrderModel> placeTriggerOrder({
    required int userId,
    required String instrumentId,
    required String side,
    required String triggerType,
    required int triggerPriceTicks,
    required int quantitySteps,
    required String marginMode,
    required String positionSide,
    String? clientTriggerOrderId,
    int? activationPriceTicks,
    int? callbackRatePpm,
    String priceSource = 'MARK',
    String orderType = 'MARKET',
    int priceTicks = 0,
    String? productLine,
  }) async {
    final payload = <String, Object?>{
      'userId': userId,
      'clientTriggerOrderId':
          clientTriggerOrderId ??
          'app-trigger-$userId-${DateTime.now().microsecondsSinceEpoch}',
      'instrumentId': instrumentId,
      'side': side,
      'triggerType': triggerType,
      'triggerPriceTicks': triggerPriceTicks,
      'activationPriceTicks': activationPriceTicks,
      'callbackRatePpm': callbackRatePpm,
      'priceSource': priceSource,
      'orderType': orderType,
      'timeInForce': orderType == 'MARKET' ? 'IOC' : 'GTC',
      'priceTicks': orderType == 'MARKET' ? 0 : priceTicks,
      'quantitySteps': quantitySteps,
      'marginMode': marginMode,
      'positionSide': positionSide,
    }..removeWhere((_, value) => value == null);
    final json = await post(
      '/api/v1/trading/trigger-orders',
      payload,
      userId: userId,
      productLine: productLine,
    );
    return TriggerOrderModel.fromJson(json);
  }

  Future<TriggerOrderBatchResult> placeTriggerOrderBatch(
    int userId,
    List<Map<String, dynamic>> orders, {
    bool atomic = false,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/trigger-orders/batch',
      {'atomic': atomic, 'orders': orders},
      userId: userId,
      productLine: productLine,
    );
    return atomic &&
            ProductMode.values.any(
              (mode) =>
                  mode.productLine == productLine && mode.tracksTriggerIntent,
            )
        ? TriggerOrderBatchResult.fromAtomicOcoJson(json)
        : TriggerOrderBatchResult.fromJson(json);
  }

  Future<TriggerOrderModel> cancelTriggerOrder(
    int userId,
    int triggerOrderId, {
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/trigger-orders/cancel',
      {'userId': userId, 'triggerOrderId': triggerOrderId},
      userId: userId,
      productLine: productLine,
    );
    return TriggerOrderModel.fromJson(json);
  }

  Future<TriggerOrderBatchResult> cancelTriggerOrderBatch(
    int userId,
    List<int> triggerOrderIds, {
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/trigger-orders/batch-cancel',
      {
        'orders': triggerOrderIds
            .map(
              (triggerOrderId) => {
                'userId': userId,
                'triggerOrderId': triggerOrderId,
              },
            )
            .toList(),
      },
      userId: userId,
      productLine: productLine,
    );
    return TriggerOrderBatchResult.fromJson(json);
  }

  Future<TriggerOrderBatchResult> cancelOpenTriggerOrders(
    int userId, {
    String? symbol,
    int limit = 1000,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/trigger-orders/cancel-open',
      {
        'userId': userId,
        ...?symbol == null ? null : {'symbol': symbol},
        'limit': limit,
      },
      userId: userId,
      productLine: productLine,
    );
    return TriggerOrderBatchResult.fromJson(json);
  }

  Future<Map<String, dynamic>> transfer({
    required int userId,
    required String sourceAccountType,
    required String targetAccountType,
    required String asset,
    required int amountUnits,
    required String idempotencyKey,
    String? emailCode,
    String? totpCode,
  }) {
    return _transferWithStableKey(
      userId: userId,
      sourceAccountType: sourceAccountType,
      targetAccountType: targetAccountType,
      asset: asset,
      amountUnits: amountUnits,
      idempotencyKey: idempotencyKey,
      emailCode: emailCode,
      totpCode: totpCode,
    );
  }

  Future<Map<String, dynamic>> _transferWithStableKey({
    required int userId,
    required String sourceAccountType,
    required String targetAccountType,
    required String asset,
    required int amountUnits,
    required String idempotencyKey,
    String? emailCode,
    String? totpCode,
  }) async {
    final body = {
      'userId': userId,
      'sourceAccountType': sourceAccountType,
      'targetAccountType': targetAccountType,
      'asset': asset,
      'amountUnits': amountUnits,
      'referenceId': idempotencyKey,
      'reason': 'mobile client transfer',
    };
    try {
      return await post(
        '/api/v1/accounts/transfers',
        body,
        userId: userId,
        headers: {
          'Idempotency-Key': idempotencyKey,
          if (emailCode != null && emailCode.trim().isNotEmpty)
            'X-Security-Email-Code': emailCode.trim(),
          if (totpCode != null && totpCode.trim().isNotEmpty)
            'X-Security-TOTP-Code': totpCode.trim(),
        },
      );
    } on ApiException catch (error) {
      final payload = asMap(_decodeJson(error.message));
      final status = payload['status'];
      if (status is String && status.trim().isNotEmpty) return payload;
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> fundingAssets(String operation) async =>
      asList(
        await _send(
          'GET',
          '/api/v1/wallet/assets',
          query: {'operation': operation},
        ),
      ).map(asMap).toList();

  Future<List<Map<String, dynamic>>> walletChains(int userId) async {
    final values = await Future.wait([
      fundingAssets('withdraw'),
      assetScales(),
    ]);
    final catalog = values[0] as List<Map<String, dynamic>>,
        scales = values[1] as Map<String, String>;
    return [
      for (final asset in catalog)
        for (final network in asList(asset['networks']).map(asMap))
          {
            'chain': network['networkCode'],
            'network': network['displayName'],
            'family': network['family'],
            'withdrawalEnabled': true,
            'tokens': [
              {
                'symbol': asset['asset'],
                'platformEnabled': true,
                'decimals': _fundingPrecision(
                  scales[asset['asset']],
                  network['chainDecimals'],
                ),
                'minWithdraw': network['minWithdrawal'],
                'withdrawalFee': network['withdrawalFee'],
              },
            ],
          },
    ];
  }

  Future<WalletPortfolio> walletPortfolio(
    int userId, {
    bool hideZero = false,
  }) async {
    final values = await Future.wait([
      get(
        '/api/v1/accounts/balances',
        query: {'userId': '$userId'},
        userId: userId,
        productLine: ProductMode.spot.productLine,
      ),
      assetScales(),
    ]);
    final balances = asMap(values[0]);
    final scales = values[1] as Map<String, String>;
    final assets = asList(balances['balances'] ?? balances['items'])
        .map((value) {
          final row = asMap(value),
              asset = asString(asMap(value)['asset']).toUpperCase();
          final available = BigInt.tryParse(asString(row['availableUnits'])),
              locked = BigInt.tryParse(asString(row['lockedUnits']));
          if (asset.isEmpty ||
              available == null ||
              locked == null ||
              !scales.containsKey(asset)) {
            throw const FormatException('资金余额或币种精度尚未同步，请刷新后重试');
          }
          double units(BigInt amount) =>
              double.parse(formatAccountUnits(amount, scales[asset]));
          return WalletAssetSummary(
            symbol: asset,
            availableBalance: units(available),
            availableBalanceText: formatAccountUnits(available, scales[asset]),
            lockedBalance: units(locked),
            totalBalance: units(available + locked),
            chains: const [],
          );
        })
        .where((row) => !hideZero || row.totalBalance != 0)
        .toList();
    return WalletPortfolio(
      generatedAt: DateTime.now().toUtc().toIso8601String(),
      assets: assets,
      assetCount: assets.length,
    );
  }

  Future<List<WalletOrderRecord>> walletOrders(
    int userId, {
    int limit = 30,
  }) async {
    final boundedLimit = limit.clamp(1, 200);
    final responses = await Future.wait([
      _send(
        'GET',
        '/api/v1/wallet/withdrawals',
        query: {'limit': '$boundedLimit'},
        userId: userId,
      ),
      _send(
        'GET',
        '/api/v1/wallet/deposits',
        query: {'limit': '$boundedLimit'},
        userId: userId,
      ),
    ]);
    final records = <WalletOrderRecord>[];
    for (var index = 0; index < responses.length; index++) {
      final rows = responses[index];
      if (rows is! List) throw const FormatException('充提记录格式异常，请重试');
      for (final value in rows) {
        final row = asMap(value);
        records.add(
          WalletOrderRecord.fromJson({
            ...row,
            'type': index == 0 ? 'WITHDRAWAL' : 'DEPOSIT',
            'refNo':
                row['gatewayWithdrawalId'] ?? row['withdrawalId'] ?? row['id'],
            'updatedAt': row['updatedAt'] ?? row['createdAt'],
          }),
        );
      }
    }
    records.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return records.take(boundedLimit).toList();
  }

  Future<WalletDepositAddress> walletDepositAddress(
    int userId, {
    required String chain,
    required String symbol,
    bool forceNew = false,
  }) async {
    if (forceNew) throw const FormatException('当前网络不支持更换充值地址，请继续使用已分配地址');
    final value = await post('/api/v1/wallet/deposit-address', {
      'asset': symbol,
      'network': chain,
    }, userId: userId);
    if (value['asset'] != symbol ||
        value['network'] != chain ||
        asString(value['address']).isEmpty) {
      throw const FormatException('充值地址与所选币种或网络不一致，请重新加载');
    }
    return WalletDepositAddress.fromJson({
      ...value,
      'chain': chain,
      'symbol': symbol,
    });
  }

  Future<Map<String, dynamic>> walletWithdrawalQuote(
    int userId, {
    required String chain,
    required String symbol,
    required String amount,
  }) => post('/api/v1/wallet/withdrawals/quote', {
    'chain': chain,
    'assetSymbol': symbol,
    'amount': amount,
  }, userId: userId);

  Future<Map<String, dynamic>> walletWithdrawalSubmission(
    int userId,
    String reference,
  ) => get(
    '/api/v1/wallet/withdrawals/submission',
    query: {'reference': reference},
    userId: userId,
  );

  Future<Map<String, dynamic>> walletWithdraw(
    int userId, {
    required String chain,
    required String symbol,
    required String toAddress,
    required String amount,
    required String idempotencyKey,
    required int networkRevision,
    String? emailCode,
    String? totpCode,
  }) {
    return post(
      '/api/v1/wallet/withdrawals',
      {
        'chain': chain,
        'assetSymbol': symbol,
        'toAddress': toAddress,
        'amount': amount,
        'externalReference': 'mobile-withdrawal:$idempotencyKey',
        'networkRevision': networkRevision,
      },
      userId: userId,
      headers: {
        'Idempotency-Key': idempotencyKey,
        if (emailCode != null && emailCode.trim().isNotEmpty)
          'X-Security-Email-Code': emailCode.trim(),
        if (totpCode != null && totpCode.trim().isNotEmpty)
          'X-Security-TOTP-Code': totpCode.trim(),
      },
    );
  }

  Future<AccountRisk?> accountRisk(
    int userId,
    String settleAsset, {
    String? accountType,
    String? productLine,
  }) async {
    try {
      final query = {'userId': '$userId', 'settleAsset': settleAsset};
      if (accountType != null) query['accountType'] = accountType;
      final json = await get(
        '/api/v1/risk/account/latest',
        query: query,
        userId: userId,
        productLine: productLine,
      );
      final reportedAt = DateTime.tryParse(asString(json['eventTime']));
      final age = reportedAt == null
          ? null
          : DateTime.now().difference(reportedAt);
      if (parseInt64(json['userId']) != userId ||
          requireString(json['settleAsset'], 'settleAsset') != settleAsset ||
          (accountType != null && json['accountType'] != accountType) ||
          !ProductMode.values.any(
            (mode) => mode.accountType == json['accountType'],
          ) ||
          (productLine != null &&
              !ProductMode.values.any(
                (mode) =>
                    mode.productLine == productLine &&
                    mode.accountType == json['accountType'],
              )) ||
          requireInt64(json['snapshotId'], 'snapshotId') < 0 ||
          age == null ||
          age > const Duration(seconds: 15) ||
          age < const Duration(seconds: -5)) {
        throw const FormatException('账户风险身份或时间无效');
      }
      requireInt64(json['walletBalanceUnits'], 'walletBalanceUnits');
      requireInt64(json['unrealizedPnlUnits'], 'unrealizedPnlUnits');
      return AccountRisk.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<List<PositionRisk>> positionRisks(
    int userId, {
    String? productLine,
  }) async {
    try {
      final json = await get(
        '/api/v1/risk/positions/latest',
        query: {'userId': '$userId'},
        userId: userId,
        productLine: productLine,
      );
      return asList(
        json['positions'],
      ).map((item) => PositionRisk.fromJson(asMap(item))).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>?> portfolioMargin(
    int userId, {
    String? productLine,
  }) async {
    try {
      return await get(
        '/api/v1/risk/portfolio-margin',
        query: {'userId': '$userId'},
        userId: userId,
        productLine: productLine,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<LiquidationOrder>> liquidationOrders(
    int userId, {
    String? productLine,
  }) async {
    final json = await get(
      '/api/v1/liquidations/orders',
      query: {'userId': '$userId', 'limit': '30'},
      userId: userId,
      productLine: productLine,
    );
    final orders = json['orders'];
    if (orders is! List) {
      throw const FormatException('强平历史响应缺少 orders 列表');
    }
    return orders
        .map((item) => LiquidationOrder.fromJson(asMap(item)))
        .toList();
  }

  Map<String, dynamic> _orderPayload({
    required int userId,
    required String symbol,
    required String side,
    required String orderType,
    required String timeInForce,
    required int priceTicks,
    required int quantitySteps,
    required String marginMode,
    required String positionSide,
    required bool reduceOnly,
    required bool postOnly,
    String? bboPriceMode,
    String? clientOrderId,
    int? takeProfitPriceTicks,
    int? stopLossPriceTicks,
    String? tpSlPriceSource,
    String? stpMode,
    int? expireTimeEpochMs,
    String? pegPriceType,
  }) {
    validateOrderPolicy(orderType, timeInForce, postOnly, bboPriceMode);
    return {
      'userId': userId,
      'clientOrderId':
          clientOrderId ?? 'app-${DateTime.now().microsecondsSinceEpoch}',
      'symbol': symbol,
      'side': side,
      'orderType': orderType,
      'timeInForce': timeInForce,
      'priceTicks': orderType == 'MARKET' ||
              orderType == 'MARKET_TO_LIMIT' ||
              orderType == 'PEGGED' ||
              bboPriceMode != null
          ? 0
          : priceTicks,
      'bboPriceMode': ?bboPriceMode,
      'expireTimeEpochMs': ?expireTimeEpochMs,
      'pegPriceType': ?pegPriceType,
      'quantitySteps': quantitySteps,
      'marginMode': marginMode,
      'positionSide': positionSide,
      'reduceOnly': reduceOnly,
      'postOnly': postOnly,
      'takeProfitPriceTicks': ?takeProfitPriceTicks,
      'stopLossPriceTicks': ?stopLossPriceTicks,
      'tpSlPriceSource': ?tpSlPriceSource,
      'stpMode': ?stpMode,
    };
  }

  // ----------------- 网格策略机器人 API -----------------
  Future<GridStrategyRecord> createGridStrategy({
    required int userId,
    required String instrumentId,
    required String productLine,
    required int lowerPriceTicks,
    required int upperPriceTicks,
    required int gridCount,
    required int totalInvestmentUnits,
    required bool isArithmetic,
    int currentPriceTicks = 0,
  }) async {
    final queryStr = currentPriceTicks > 0 ? '?currentPriceTicks=$currentPriceTicks' : '';
    final json = await post(
      '/api/v1/trading/grid/create$queryStr',
      {
        'instrumentId': instrumentId,
        'productLine': productLine,
        'lowerPriceTicks': lowerPriceTicks,
        'upperPriceTicks': upperPriceTicks,
        'gridCount': gridCount,
        'totalInvestmentUnits': totalInvestmentUnits,
        'isArithmetic': isArithmetic,
      },
      userId: userId,
      productLine: productLine,
    );
    return GridStrategyRecord.fromJson(json);
  }

  Future<List<GridStrategyRecord>> loadGridStrategies({
    int? userId,
    String? productLine,
  }) async {
    final raw = await _send(
      'GET',
      '/api/v1/trading/grid/list',
      userId: userId,
      productLine: productLine,
    );
    final list = asList(raw);
    return list.map((item) => GridStrategyRecord.fromJson(asMap(item))).toList();
  }

  Future<GridStrategyRecord> stopGridStrategy(
    int strategyId, {
    int? userId,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/trading/grid/$strategyId/stop',
      {},
      userId: userId,
      productLine: productLine,
    );
    return GridStrategyRecord.fromJson(json);
  }

  // ----------------- VIP 阶梯费率 API -----------------
  Future<List<VipTierModel>> loadVipLevels({int? userId, String? productLine}) async {
    final raw = await _send(
      'GET',
      '/api/v1/trading/fees/vip/levels',
      userId: userId,
      productLine: productLine,
    );
    final list = asList(raw);
    return list.map((item) => VipTierModel.fromJson(asMap(item))).toList();
  }

  Future<UserVipStatusModel> loadMyVipStatus(int userId, {String? productLine}) async {
    final json = await get(
      '/api/v1/trading/fees/vip/my-status',
      userId: userId,
      productLine: productLine,
    );
    return UserVipStatusModel.fromJson(json);
  }

  Future<UserVipStatusModel> evaluateMyVip(int userId, {String? productLine}) async {
    final queryStr = productLine != null && productLine.isNotEmpty ? '?productLine=$productLine' : '';
    final json = await post(
      '/api/v1/trading/fees/vip/evaluate$queryStr',
      {},
      userId: userId,
      productLine: productLine,
    );
    return UserVipStatusModel.fromJson(json);
  }

  // ----------------- 主子账户体系 API -----------------
  Future<SubAccountModel> createSubAccount(
    int parentUserId, {
    required String subAccountName,
    String permissions = 'TRADING',
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/sub-account/create',
      {
        'subAccountName': subAccountName,
        'permissions': permissions,
      },
      userId: parentUserId,
      productLine: productLine,
    );
    return SubAccountModel.fromJson(json);
  }

  Future<List<SubAccountModel>> loadSubAccounts(int parentUserId, {String? productLine}) async {
    final raw = await _send(
      'GET',
      '/api/v1/sub-account/list',
      userId: parentUserId,
      productLine: productLine,
    );
    final list = asList(raw);
    return list.map((item) => SubAccountModel.fromJson(asMap(item))).toList();
  }

  Future<SubAccountTransferResult> transferSubAccount(
    int parentUserId, {
    required int subUserId,
    required bool fromParentToSub,
    required String asset,
    required int amountUnits,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/sub-account/transfer',
      {
        'subUserId': subUserId,
        'fromParentToSub': fromParentToSub,
        'asset': asset,
        'amountUnits': amountUnits,
      },
      userId: parentUserId,
      productLine: productLine,
    );
    return SubAccountTransferResult.fromJson(json);
  }

  // ----------------- 默克尔树资产储备证明 (PoR) API -----------------
  Future<PorSnapshotModel> loadLatestPor({int? userId, String? productLine}) async {
    final json = await get(
      '/api/v1/compliance/por/latest',
      userId: userId,
      productLine: productLine,
    );
    return PorSnapshotModel.fromJson(json);
  }

  Future<UserPorProofModel> loadMyPorProof(int userId, {String? productLine}) async {
    final json = await get(
      '/api/v1/compliance/por/my-proof',
      userId: userId,
      productLine: productLine,
    );
    return UserPorProofModel.fromJson(json);
  }

  Future<VerifyPorResult> verifyPorProof(
    int userId, {
    required String rootHash,
    required Object userLiabilityUsd,
    required String userNonce,
    required List<MerkleProofStepModel> proofPath,
    String? productLine,
  }) async {
    final json = await post(
      '/api/v1/compliance/por/verify',
      {
        'rootHash': rootHash,
        'userId': userId,
        'userLiabilityUsd': userLiabilityUsd,
        'userNonce': userNonce,
        'proofPath': proofPath.map((step) => step.toJson()).toList(),
      },
      userId: userId,
      productLine: productLine,
    );
    return VerifyPorResult.fromJson(json);
  }

  Future<List<Map<String, dynamic>>> notifications({
    String? category,
    bool unreadOnly = false,
    int limit = 100,
  }) async {
    final query = <String, String>{
      'limit': limit.toString(),
      'unreadOnly': unreadOnly.toString(),
    };
    if (category != null && category.isNotEmpty && category != 'ALL') {
      query['category'] = category;
    }
    return asList(
      await _send('GET', '/api/v1/notifications', query: query),
    ).map(asMap).toList();
  }

  Future<int> unreadNotificationsCount() async {
    final map = asMap(await _send('GET', '/api/v1/notifications/unread-count'));
    final raw = map['unreadCount'];
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw) ?? 0;
    return 0;
  }

  Future<void> registerDeviceToken({
    required String deviceToken,
    required String platform,
    String? deviceName,
    String? locale,
  }) async {
    await post('/api/v1/user/devices/register', {
      'deviceToken': deviceToken,
      'platform': platform,
      'deviceName': ?deviceName,
      'locale': ?locale,
    });
  }

  Future<bool> unregisterDeviceToken({required String deviceToken}) async {
    final res = await post('/api/v1/user/devices/unregister', {
      'deviceToken': deviceToken,
    });
    return res['success'] == true;
  }

  Future<Map<String, dynamic>> getNotificationPreferences() async {
    return asMap(await _send('GET', '/api/v1/user/notification-preferences'));
  }

  Future<Map<String, dynamic>> updateNotificationPreferences(
    Map<String, dynamic> preferences,
  ) async {
    return put('/api/v1/user/notification-preferences', preferences);
  }

  Future<List<Map<String, dynamic>>> socialBindings() async {
    final res = asMap(await _send('GET', '/api/v1/user/social/bindings'));
    return asList(res['providers']).map(asMap).toList();
  }

  Future<Map<String, dynamic>> startSocialBind(String provider) async {
    return post('/api/v1/user/social/bind/${provider.toLowerCase()}/start', {});
  }

  Future<void> unbindSocialProvider(String provider) async {
    await _send('DELETE', '/api/v1/user/social/bindings/${provider.toLowerCase()}');
  }

  Future<Map<String, dynamic>> socialAuthProviders() async {
    return asMap(await _send('GET', '/api/v1/auth/social/providers'));
  }

  Future<Map<String, dynamic>> startSocialAuth(
    String provider, {
    String? inviteCode,
  }) async {
    return post('/api/v1/auth/social/${provider.toLowerCase()}/start', {
      if (inviteCode != null && inviteCode.trim().isNotEmpty)
        'inviteCode': inviteCode.trim(),
    });
  }

  Future<Map<String, dynamic>> completeSocialAuth(
    String provider, {
    required String flowId,
    required String verifier,
  }) async {
    return post('/api/v1/auth/social/${provider.toLowerCase()}/complete', {
      'flowId': flowId,
      'verifier': verifier,
    });
  }

  Future<Map<String, dynamic>> put(
    String path,
    Map<String, dynamic> body, {
    Map<String, String>? query,
    Map<String, String>? headers,
    int? userId,
    String? productLine,
    bool unwrapResponseResult = false,
  }) async {
    return asMap(
      await _send(
        'PUT',
        path,
        query: query,
        body: body,
        headers: headers,
        userId: userId,
        productLine: productLine,
        unwrapResponseResult: unwrapResponseResult,
      ),
    );
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    Map<String, String>? headers,
    int? userId,
    String? productLine,
    bool unwrapResponseResult = false,
  }) async {
    return asMap(
      await _send(
        'GET',
        path,
        query: query,
        headers: headers,
        userId: userId,
        productLine: productLine,
        unwrapResponseResult: unwrapResponseResult,
      ),
    );
  }

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    int? userId,
    String? productLine,
    Map<String, String>? headers,
    bool unwrapResponseResult = false,
  }) async {
    return asMap(
      await _send(
        'POST',
        path,
        body: body,
        headers: headers,
        userId: userId,
        productLine: productLine,
        unwrapResponseResult: unwrapResponseResult,
      ),
    );
  }

  Future<Map<String, dynamic>> _sendMap(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    return asMap(await _send(method, path, body: body, headers: headers));
  }

  String _kycContentType(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      _ => 'image/jpeg',
    };
  }

  String _safeFileName(String fileName) {
    final value = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return value.isEmpty ? 'document' : value;
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    int? userId,
    String? productLine,
    bool unwrapResponseResult = false,
  }) async {
    return _withRequest(
      (scope) => _sendAuthenticated(
        method,
        path,
        query: query,
        body: body,
        headers: headers,
        userId: userId,
        productLine: productLine,
        unwrapResponseResult: unwrapResponseResult,
        scope: scope,
      ),
    );
  }

  Future<Object?> _sendAuthenticated(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    int? userId,
    String? productLine,
    bool unwrapResponseResult = false,
    required _HttpRequestScope scope,
  }) async {
    final originalToken = _accessToken;
    final originalUser = _sessionUserId;
    final originalOperatingUser = _operatingUserId;
    try {
      return await _sendOnce(
        method,
        path,
        query: query,
        body: body,
        headers: headers,
        userId: userId,
        productLine: productLine,
        unwrapResponseResult: unwrapResponseResult,
        scope: scope,
      );
    } on ApiException catch (error) {
      if (!path.startsWith('/api/v1/auth/')) {
        await _expireIfRejected(
          error,
          originalToken,
          originalUser,
          originalOperatingUser,
        );
      }
      rethrow;
    }
  }

  /// 网关返回 401 表示会话已失效（过期、被踢下线、被冻结）：清除本地登录状态。
  /// 只处理网关真实返回的 401，且账号没有在请求期间切换。
  Future<void> _expireIfRejected(
    ApiException error,
    String? originalToken,
    int? originalUser, [
    int? originalOperatingUser,
  ]) async {
    if (!error.fromGateway ||
        error.statusCode != 401 ||
        originalToken == null ||
        originalToken != _accessToken ||
        originalUser != _sessionUserId ||
        (originalOperatingUser != null &&
            originalOperatingUser != _operatingUserId)) {
      return;
    }
    setSession(null);
    await onSessionExpired?.call();
  }

  Future<Object?> _sendOnce(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    int? userId,
    String? productLine,
    bool unwrapResponseResult = false,
    required _HttpRequestScope scope,
  }) async {
    final token = _accessToken;
    final operatingPath = path.startsWith('/api/v1/trading/') ||
        path.startsWith('/api/v1/accounts') ||
        path.startsWith('/api/v1/gateway/account') ||
        path.startsWith('/api/v1/realtime/') ||
        path.startsWith('/api/v1/portfolio/') ||
        path.startsWith('/api/v1/risk/') ||
        path.startsWith('/api/v1/liquidations/') ||
        path.startsWith('/api/v1/insurance/') ||
        path.startsWith('/api/v1/adl/');
    if (switchingOperatingAccount && operatingPath) {
      throw ApiException(409, '正在切换账户，请稍候');
    }
    if (_operatingUserId != _sessionUserId && path.startsWith('/api/v1/wallet/')) {
      throw ApiException(403, '请切回主账号操作充值或链上提现');
    }
    final expectedUserId = operatingPath ? _operatingUserId : _sessionUserId;
    if (userId != null && expectedUserId != null && userId != expectedUserId) {
      throw ApiException(401, '登录账户已变化，未发送请求');
    }
    if ((path.startsWith('/api/v1/trading/') || path.startsWith('/api/v1/accounts') || path.startsWith('/api/v1/instruments')) && !path.contains('/wallet/')) {
      final symbol = asString(body?['symbol'] ?? query?['symbol']);
      final instrument = instrumentCatalog
          .where(
            (i) =>
                i.symbol == symbol &&
                (productLine == null || i.mode.productLine == productLine),
          )
          .firstOrNull;
      if (instrument != null && instrument.instrumentId.isNotEmpty) {
        if (query?.containsKey('symbol') == true) {
          query = {...query!}..remove('symbol');
          query['instrumentId'] = instrument.instrumentId;
        }
        if (body?.containsKey('symbol') == true) {
          body = {...body!}..remove('symbol');
          body['instrumentId'] = instrument.instrumentId;
        }
      }
    }
    final base = Uri.parse(config.gatewayBaseUrl);
    final uri = base.replace(
      path: path,
      queryParameters: query == null || query.isEmpty ? null : query,
    );
    final deviceId = await resolveDeviceId();
    final deviceName = await resolveDeviceName();
    scope.checkActive();
    final request = await scope.open(_httpClient.openUrl(method, uri));
    if (token != _accessToken) {
      throw ApiException(401, '登录账户已变化，未发送请求');
    }
    request.headers.contentType = ContentType.json;
    request.headers.set('X-Device-Id', deviceId);
    request.headers.set('X-Device-Name', deviceName);
    final credentialRequest =
        path.startsWith('/api/v1/auth/') &&
        !const {
          '/api/v1/auth/me',
          '/api/v1/auth/session',
          '/api/v1/auth/preferences',
          '/api/v1/auth/verify-email',
          '/api/v1/auth/resend-email-verification',
        }.contains(path);
    if (_accessToken != null && !credentialRequest) {
      request.headers.set('Authorization', 'Bearer $_accessToken');
    }
    headers?.forEach(request.headers.set);
    if (credentialRequest && _legalAcceptance.isNotEmpty) {
      request.headers.set('X-Legal-Acceptance', _legalAcceptance);
    }
    if (userId != null) request.headers.set('X-User-Id', '$userId');
    if (productLine != null && productLine.isNotEmpty) {
      request.headers.set('X-Product-Line', productLine);
    }
    if (body != null) {
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    final rawBytes = await scope.read(response, maxBytes: maxResponseBytes);
    scope.checkActive();
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        SmdbCodec.isSmdb(rawBytes)) {
      return normalizeInstruments(
        SmdbCodec.decodeRest(rawBytes),
        productLine,
      );
    }
    final payload = utf8.decode(rawBytes);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.response(
        response,
        payload.isEmpty ? response.reasonPhrase : payload,
      );
    }
    if (payload.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(payload);
    scope.checkActive();
    if (method == 'POST' &&
        path.startsWith('/api/v1/trading/orders') &&
        decoded is Map &&
        decoded.containsKey('outcome')) {
      final receipt = asMap(decoded);
      final result = receipt['result'];
      if (receipt['outcome'] == 'TERMINAL' && result is Map) {
        return normalizeInstruments(result, productLine);
      }
      if (['MATCHING_PENDING', 'RESULT_UNKNOWN'].contains(receipt['outcome'])) {
        throw PendingTradingCommand(asString(receipt['commandId']));
      }
      throw ApiException(409, jsonEncode(receipt));
    }
    if (unwrapResponseResult) {
      final json = asMap(decoded);
      return _unwrapResponseResult(json);
    }
    return normalizeInstruments(decoded, productLine);
  }

  Map<String, dynamic> _unwrapResponseResult(Map<String, dynamic> json) {
    if (!json.containsKey('code') ||
        !json.containsKey('message') ||
        !json.containsKey('data')) {
      return json;
    }
    final code = asInt(json['code']);
    if (code != 0) {
      throw ApiException(
        code,
        asString(json['message'], fallback: 'request failed'),
      );
    }
    final data = json['data'];
    if (data is List) return {'items': data};
    if (data == null) return <String, dynamic>{};
    return asMap(data);
  }
}

/// A cancelled write may already have reached the server; its existing intent
/// and idempotency key must still be used to resolve the outcome.
class ApiRequestCancellation {
  final _listeners = <void Function()>{};
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void _listen(void Function() listener) {
    if (_cancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final listener in _listeners.toList()) {
      listener();
    }
    _listeners.clear();
  }
}

class ApiRequestCancelled implements Exception {
  const ApiRequestCancelled();
  @override
  String toString() => '请求已取消';
}

class ApiResponseTooLarge implements Exception {
  const ApiResponseTooLarge(this.maxBytes);
  final int maxBytes;
  @override
  String toString() => '响应超过大小限制，请缩小查询范围后重试';
}

/// One deadline and cancellation boundary owns both the request and body stream.
class _HttpRequestScope {
  _HttpRequestScope(this.timeout) {
    _timer = Timer(timeout, () => cancel(TimeoutException('请求超时', timeout)));
  }

  final Duration timeout;
  final _elapsed = Stopwatch()..start();
  final _interrupted = Completer<Object>();
  late final Timer _timer;
  HttpClientRequest? _request;
  StreamSubscription<List<int>>? _body;
  void Function(Object)? _failBody;
  Object? _error;

  Future<T> run<T>(Future<T> Function() action) => Future.any([
    Future<T>.sync(action),
    _interrupted.future.then<T>((error) => throw error),
  ]);

  void checkActive() {
    if (_error == null && _elapsed.elapsed >= timeout) {
      cancel(TimeoutException('请求超时', timeout));
    }
    final error = _error;
    if (error != null) throw error;
  }

  Future<HttpClientRequest> open(Future<HttpClientRequest> opening) async {
    final request = await opening;
    // abort() completes done with an error, even before close() is called.
    unawaited(request.done.then<void>((_) {}, onError: (Object _) {}));
    _request = request;
    if (_error != null) request.abort(_error);
    checkActive();
    return request;
  }

  Future<Uint8List> read(
    HttpClientResponse response, {
    required int maxBytes,
  }) async {
    final bytes = BytesBuilder(copy: false);
    final result = Completer<Uint8List>();
    void fail(Object error) {
      if (!result.isCompleted) result.completeError(error);
    }

    _failBody = fail;
    final subscription = response.listen(
      (chunk) {
        if (chunk.length > maxBytes - bytes.length) {
          cancel(ApiResponseTooLarge(maxBytes));
          return;
        }
        bytes.add(chunk);
      },
      onError: fail,
      onDone: () {
        if (!result.isCompleted) result.complete(bytes.takeBytes());
      },
      cancelOnError: true,
    );
    _body = subscription;
    if (_error != null) {
      fail(_error!);
      unawaited(subscription.cancel());
    }
    if (response.contentLength > maxBytes) {
      cancel(ApiResponseTooLarge(maxBytes));
    }
    try {
      return await result.future;
    } finally {
      if (identical(_body, subscription)) {
        _body = null;
        _failBody = null;
      }
      await subscription.cancel();
    }
  }

  void cancel(Object error) {
    if (_error != null) return;
    _error = error;
    _timer.cancel();
    _request?.abort(error);
    _failBody?.call(error);
    final body = _body;
    if (body != null) unawaited(body.cancel());
    _interrupted.complete(error);
  }

  void close() {
    _timer.cancel();
    _elapsed.stop();
    // A header/authentication/write failure must also release the connection.
    _request?.abort();
    final body = _body;
    if (body != null) unawaited(body.cancel());
  }
}

Object? _decodeJson(String value) {
  try {
    return jsonDecode(value);
  } on FormatException {
    return null;
  }
}

String clientErrorMessage(Object error) {
  if (error is ApiException) return error.toString();
  if (error is FormatException) return error.message;
  if (error is TimeoutException) return '请求超时，请检查网络后重试';
  if (error is SocketException) return '网络连接失败，请检查网络后重试';
  final detail = error.toString();
  if (RegExp(r'[\u4e00-\u9fff]').hasMatch(detail) &&
      detail.length <= 200 &&
      !RegExp(
        r'Aeron|Exception|Kafka|SQL|stack|<html',
        caseSensitive: false,
      ).hasMatch(detail)) {
    return detail;
  }
  return '操作未完成，请稍后重试';
}

class PendingTradingCommand extends ApiException {
  PendingTradingCommand(this.commandId) : super(202, '委托已受理，结果待确认，请勿重复提交');
  final String commandId;
  @override
  String toString() => message;
}

bool isDefinitiveOrderRejection(Object error) {
  if (error is! ApiException) return false;
  final receipt = asMap(_decodeJson(error.message));
  if (receipt['commandId'] is String &&
      receipt['code'] is String &&
      (receipt['outcome'] == 'NOT_ACCEPTED' ||
          (receipt['outcome'] == 'TERMINAL' && receipt['code'] != 'NONE'))) {
    return true;
  }
  return error.statusCode >= 400 &&
      error.statusCode < 500 &&
      ![408, 409, 425, 429].contains(error.statusCode);
}

class ApiException implements Exception {
  ApiException(
    this.statusCode,
    this.message, {
    this.retryAfterSeconds,
    this.fromGateway = false,
  });

  factory ApiException.response(HttpClientResponse response, String message) {
    final header = response.headers.value(HttpHeaders.retryAfterHeader)?.trim();
    int? seconds = header == null ? null : int.tryParse(header);
    if (seconds == null && header != null) {
      try {
        seconds =
            (HttpDate.parse(header).difference(DateTime.now()).inMilliseconds /
                    1000)
                .ceil();
      } on FormatException {
        // Ignore malformed optional response metadata; preserve the HTTP failure.
      }
    }
    return ApiException(
      response.statusCode,
      message,
      retryAfterSeconds: seconds == null ? null : math.max(1, seconds),
      fromGateway: true,
    );
  }

  final int statusCode;
  final String message;
  final int? retryAfterSeconds;

  /// 状态码来自网关的真实响应；本地校验失败抛出的同码异常为 false。
  final bool fromGateway;

  @override
  String toString() {
    if (statusCode == 429 && retryAfterSeconds != null) {
      return '操作过于频繁，请在 $retryAfterSeconds 秒后重试';
    }
    String code = '', detail = message, reason = '', frozenUntil = '';
    try {
      final payload = asMap(jsonDecode(message));
      final error = payload['error'];
      final value = error is Map ? asMap(error) : payload;
      code = asString(value['code']);
      detail = asString(value['message'] ?? value['detail']);
      reason = asString(value['reason']).trim();
      frozenUntil = asString(value['frozenUntil']).trim();
    } catch (_) {}
    if (code == 'ACCOUNT_FROZEN') {
      final reasonText = reason.isEmpty ? '管理员封禁' : reason;
      final untilText = _formatFrozenUntil(frozenUntil);
      return '账号已被封禁\n原因：$reasonText\n解封时间：$untilText';
    }
    const messages = {
      'INVALID_COMMAND': '操作未完成，请刷新状态后重试',
      'INSUFFICIENT_BALANCE': '可用余额不足',
      'INSUFFICIENT_MARGIN': '可用保证金不足',
      'INVALID_VERIFICATION_CODE': '验证码不正确或已过期',
      'INVALID_CREDENTIALS': '账号或密码不正确',
      'SECURITY_HOLD': '账户处于安全保护期，请稍后重试',
      'WITHDRAWAL_COOLDOWN': '安全设置变更后处于提币保护期内，到期将自动恢复',
      'WITHDRAWAL_RESTRICTED': '安全设置变更后处于提币保护期内，到期将自动恢复',
      'KYC_EXPIRED': '身份认证已过期，请先重新提交认证',
      'KYC_REQUIRED': '请先完成身份认证后再操作',
      'OPEN_ORDER_LIMIT_EXCEEDED': '当前产品线未成交委托已达上限，请先撤销部分订单',
      'SUB_ACCOUNT_LIMIT_EXCEEDED': '子账号数量已达上限（最多 10 个）',
      'CROSS_MARGIN_ADJUSTMENT_UNSUPPORTED': '仅逐仓模式支持手动调整保证金',
      'ISOLATED_MARGIN_REQUIRED': '仅逐仓模式支持手动调整保证金',
      'ORDER_NOT_FOUND': '该订单已成交或已撤销，请刷新查看最新状态',
      'TOO_MANY_REQUESTS': '操作过于频繁，请稍后重试',
      'LOGIN_RECENT_AUTHENTICATION_REQUIRED': '请重新登录后继续安全设置',
      'LOGIN_CONTACT_MISSING': '请先绑定邮箱或手机号，再绑定身份验证器',
      'LOGIN_PASSWORD_INVALID': '登录密码不正确',
      'REQUEST_EXCEEDS_RATE_BURST': '请减小批量数量或查询条数后重试',
      'GATEWAY_BUSY': '网关暂时繁忙，请先确认操作结果后再重试',
      'RATE_LIMIT_STORAGE_UNAVAILABLE': '网关暂时不可用，请先确认操作结果后再重试',
    };
    if (messages.containsKey(code)) return messages[code]!;
    if (messages.containsKey(detail)) return messages[detail]!;
    if (statusCode == 404 &&
        detail.toLowerCase().contains('product is not enabled')) {
      return '该产品线暂未开放';
    }
    if (detail.isNotEmpty &&
        !RegExp(
          r'Aeron|Valkey|Redis|Lua|Exception|Kafka|SQL|stack|<html',
          caseSensitive: false,
        ).hasMatch(detail) &&
        detail.length <= 240) {
      return detail;
    }
    return switch (statusCode) {
      401 => '登录已失效，请重新登录',
      403 => '当前账户暂不允许此操作，请检查认证与安全状态',
      409 => '状态已变化，请刷新后重试',
      423 => '账户处于安全保护期，请稍后重试',
      428 => '请先完成所需的安全验证',
      429 => '操作过于频繁，请稍后重试',
      >= 500 => '服务暂时不可用，请稍后重试',
      _ => '操作未完成，请检查输入后重试',
    };
  }

  static String _formatFrozenUntil(String iso) {
    if (iso.isEmpty) return '永久封禁';
    final parsed = DateTime.tryParse(iso)?.toLocal();
    if (parsed == null) return iso;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${parsed.year}-${two(parsed.month)}-${two(parsed.day)} '
        '${two(parsed.hour)}:${two(parsed.minute)}';
  }
}

class RealtimeClient {
  RealtimeClient(this.config);

  final AppConfig config;
  WebSocket? _socket;
  Timer? _applicationHeartbeat;
  StreamSubscription<dynamic>? _subscription;
  bool _closing = false;
  int? _closeCode;
  int? get closeCode => _closeCode;
  Duration retryAfter = Duration.zero;
  int _connectionGeneration = 0;
  bool _authenticated = false;
  bool _authenticationRequested = false;
  int? _expectedUserId;
  int _tradingCommandSeq = 0;
  final Map<String, _PendingWsCommand> _pendingTradingCommands = {};

  bool get isTradingChannelReady =>
      !_closing &&
      _socket != null &&
      _socket!.readyState == WebSocket.open &&
      _authenticated &&
      _expectedUserId != null;

  bool isTradingReadyForUser(int userId) =>
      isTradingChannelReady && _expectedUserId == userId;

  Future<Map<String, dynamic>> sendTradingCommand({
    required String op,
    required String productLine,
    required int userId,
    required Map<String, dynamic> data,
    Duration timeout = const Duration(seconds: 10),
  }) {
    final socket = _socket;
    if (!isTradingReadyForUser(userId) || socket == null) {
      return Future<Map<String, dynamic>>.error(
        StateError('WebSocket trading channel is not authenticated'),
      );
    }
    final id = 'ws-ord-${++_tradingCommandSeq}';
    final completer = Completer<Map<String, dynamic>>();
    final timer = Timer(timeout, () {
      final pending = _pendingTradingCommands.remove(id);
      if (pending != null && !pending.completer.isCompleted) {
        pending.completer.completeError(
          TimeoutException('WebSocket trading command timed out', timeout),
        );
      }
    });
    _pendingTradingCommands[id] = _PendingWsCommand(completer, timer);
    try {
      socket.add(
        jsonEncode({
          'op': op,
          'id': id,
          'productLine': productLine,
          'data': data,
        }),
      );
    } catch (error, stack) {
      timer.cancel();
      _pendingTradingCommands.remove(id);
      completer.completeError(error, stack);
    }
    return completer.future;
  }

  void _failPendingTradingCommands(Object reason) {
    if (_pendingTradingCommands.isEmpty) return;
    final entries = _pendingTradingCommands.values.toList();
    _pendingTradingCommands.clear();
    for (final entry in entries) {
      entry.timer.cancel();
      if (!entry.completer.isCompleted) {
        entry.completer.completeError(reason);
      }
    }
  }
  final _c2cEvents = StreamController<Map<String, dynamic>>.broadcast(
    sync: true,
  );
  int? _c2cOwner;
  String? _c2cConversation;
  String _c2cAfter = '0', _c2cAfterEvent = '0';
  bool _c2cInstalled = false;
  String? _c2cInstalledConversation;

  /// Chat is another subscription on this socket, scoped to the trading user.
  Stream<Map<String, dynamic>> c2cEvents(int owner) => _c2cEvents.stream.where(
    (_) => _authenticated && _expectedUserId == owner && _c2cOwner == owner,
  );

  void watchC2c({
    required int owner,
    String? conversationId,
    String after = '0',
    String afterEvent = '0',
  }) {
    if (owner <= 0 || (_expectedUserId != null && owner != _expectedUserId)) {
      throw StateError('聊天账户与当前交易登录不匹配');
    }
    if (conversationId != null &&
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(conversationId)) {
      throw const FormatException('聊天会话标识无效');
    }
    for (final cursor in [after, afterEvent]) {
      if (!RegExp(r'^(0|[1-9][0-9]{0,18})$').hasMatch(cursor) ||
          BigInt.parse(cursor) > BigInt.parse('9223372036854775807')) {
        throw const FormatException('聊天游标无效');
      }
    }
    final canonicalConversation = conversationId?.toLowerCase();
    final same =
        _c2cOwner == owner && _c2cConversation == canonicalConversation;
    _c2cOwner = owner;
    _c2cConversation = canonicalConversation;
    if (!same || BigInt.parse(after) > BigInt.parse(_c2cAfter)) {
      _c2cAfter = after;
    }
    if (!same || BigInt.parse(afterEvent) > BigInt.parse(_c2cAfterEvent)) {
      _c2cAfterEvent = afterEvent;
    }
    _reconcileC2c();
  }

  void stopC2c(int owner) {
    if (_c2cOwner != owner) return;
    if (_c2cInstalled && _authenticated && _expectedUserId == owner) {
      _socket?.add(jsonEncode({'op': 'c2c.stop'}));
    }
    _c2cOwner = null;
    _c2cConversation = null;
    _c2cAfter = _c2cAfterEvent = '0';
    _c2cInstalled = false;
    _c2cInstalledConversation = null;
  }

  void _reconcileC2c() {
    final socket = _socket;
    if (socket == null ||
        socket.readyState != WebSocket.open ||
        !_authenticated ||
        _c2cOwner != _expectedUserId ||
        _c2cOwner == null) {
      return;
    }
    if (!_c2cInstalled) {
      socket.add(jsonEncode({'op': 'c2c.inbox'}));
      _c2cInstalled = true;
    }
    if (_c2cInstalledConversation == _c2cConversation) return;
    if (_c2cInstalledConversation != null) {
      socket.add(jsonEncode({'op': 'c2c.unwatch'}));
    }
    if (_c2cConversation != null) {
      socket.add(
        jsonEncode({
          'op': 'c2c.watch',
          'conversationId': _c2cConversation,
          'after': _c2cAfter,
          'afterEvent': _c2cAfterEvent,
        }),
      );
    }
    _c2cInstalledConversation = _c2cConversation;
  }

  static const _privateChannels = {
    'accountState',
    'orders',
    'triggerOrders',
    'executionReports',
    'positions',
    'accountRisk',
    'positionRisk',
  };

  bool _isPrivate(Map<String, dynamic> message) =>
      message['op'] == 'snapshot' ||
      _privateChannels.contains(message['channel']);
  final _desired = <String, Map<String, Object?>>{};
  final _installed = <String, Map<String, Object?>>{};

  void replaceSubscriptions(List<Map<String, Object?>> subscriptions) {
    _desired.clear();
    for (final s in subscriptions) {
      _desired['${s['productLine']}:${s['channel']}:${s['instrumentId'] ?? s['symbol'] ?? '*'}:${s['period'] ?? ''}'] =
          s;
    }
    _reconcileSubscriptions();
  }

  void _reconcileSubscriptions() {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open) return;
    final allowed = <String, Map<String, Object?>>{
      for (final entry in _desired.entries)
        if (!_privateChannels.contains(entry.value['channel']) ||
            _authenticated)
          entry.key: entry.value,
    };
    for (final e in _installed.entries) {
      if (!allowed.containsKey(e.key)) {
        socket.add(jsonEncode({'op': 'unsubscribe', 'id': e.key, ...e.value}));
      }
    }
    for (final e in allowed.entries) {
      if (!_installed.containsKey(e.key)) {
        socket.add(jsonEncode({'op': 'subscribe', 'id': e.key, ...e.value}));
      }
    }
    _installed
      ..clear()
      ..addAll(allowed);
  }

  /// Request a fresh baseline for one installed channel without disturbing others.
  void resubscribe(Map<String, Object?> subscription) {
    final key =
        '${subscription['productLine']}:${subscription['channel']}:${subscription['instrumentId'] ?? subscription['symbol'] ?? '*'}:${subscription['period'] ?? ''}';
    final installed = _installed[key];
    final socket = _socket;
    if (installed == null ||
        socket == null ||
        socket.readyState != WebSocket.open) {
      return;
    }
    socket.add(jsonEncode({'op': 'unsubscribe', 'id': key, ...installed}));
    socket.add(jsonEncode({'op': 'subscribe', 'id': key, ...installed}));
  }

  static bool _messageTooLarge(String value) {
    const maxBytes = 4 * 1024 * 1024;
    // UTF-8 needs at most three bytes per UTF-16 code unit. Ordinary frames
    // therefore need no additional scan or full encoded payload allocation.
    if (value.length <= maxBytes ~/ 3) return false;
    if (value.length > maxBytes) return true;
    var bytes = 0;
    for (var index = 0; index < value.length; index++) {
      final unit = value.codeUnitAt(index);
      if (unit <= 0x7f) {
        bytes++;
      } else if (unit <= 0x7ff) {
        bytes += 2;
      } else if (unit >= 0xd800 &&
          unit <= 0xdbff &&
          index + 1 < value.length &&
          value.codeUnitAt(index + 1) >= 0xdc00 &&
          value.codeUnitAt(index + 1) <= 0xdfff) {
        bytes += 4;
        index++;
      } else {
        bytes += 3;
      }
      if (bytes > maxBytes) return true;
    }
    return false;
  }

  Future<void> connect({
    int? userId,
    String? accessToken,
    required void Function(Map<String, dynamic>) onEvent,
    required void Function(Object error) onError,
    void Function()? onDone,
  }) async {
    final generation = ++_connectionGeneration;
    if (_c2cOwner != userId) {
      _c2cOwner = null;
      _c2cConversation = null;
      _c2cAfter = _c2cAfterEvent = '0';
    }
    await _closeCurrent();
    if (generation != _connectionGeneration) return;
    _closing = false;
    _closeCode = null;
    final base = Uri.parse(config.websocketUrl);
    final query = <String, String>{...base.queryParameters}
      ..remove('token')
      ..remove('userId')
      ..remove('productLine');
    if (userId != null) {
      if (config.localWebSocketUserFallback) {
        query['userId'] = '$userId';
      }
    }
    final uri = base.replace(queryParameters: query);
    var expired = false;
    final pending = WebSocket.connect(uri.toString());
    unawaited(
      pending.then((socket) async {
        if (expired || generation != _connectionGeneration) {
          await socket.close();
        }
      }, onError: (Object _) {}),
    );
    final socket = await pending.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        expired = true;
        throw TimeoutException('实时连接超时');
      },
    );
    if (generation != _connectionGeneration) {
      await socket.close();
      return;
    }
    socket.pingInterval = const Duration(seconds: 20);
    _socket = socket;
    _applicationHeartbeat = Timer.periodic(const Duration(seconds: 20), (_) {
      if (generation == _connectionGeneration &&
          socket.readyState == WebSocket.open) {
        try {
          socket.add(jsonEncode({'op': 'ping'}));
        } catch (_) {
          // Socket may transition to closing concurrently.
        }
      }
    });
    _installed.clear();
    _desired.clear();
    _authenticated = false;
    _authenticationRequested = accessToken != null && accessToken.isNotEmpty;
    _expectedUserId = userId;
    _subscription = socket.listen(
      (message) {
        if (generation != _connectionGeneration) return;
        try {
          final Map<String, dynamic> decoded;
          if (message is List<int>) {
            if (message.length > 32 * 1024 * 1024) {
              unawaited(socket.close(WebSocketStatus.messageTooBig, '二进制消息超过限制'));
              throw const FormatException('实时消息超过大小限制');
            }
            final bytes = message is Uint8List
                ? message
                : Uint8List.fromList(message);
            decoded = SmdbCodec.decodeWsEvent(bytes);
          } else if (message is String) {
            if (_messageTooLarge(message)) {
              unawaited(socket.close(WebSocketStatus.messageTooBig, '文本消息超过限制'));
              throw const FormatException('实时消息超过大小限制');
            }
            final raw = jsonDecode(message);
            if (raw is! Map<String, dynamic>) {
              throw const FormatException('实时消息结构无效');
            }
            decoded = raw;
          } else {
            unawaited(socket.close(WebSocketStatus.unsupportedData, '不支持的消息类型'));
            throw const FormatException('实时消息类型不受支持');
          }
          if (decoded['op'] == 'error') {
            final error = asMap(decoded['data']);
            if (const [
              'RATE_LIMITED',
              'GATEWAY_BUSY',
              'RATE_LIMIT_STORAGE_UNAVAILABLE',
              'WEBSOCKET_CONNECTION_LIMIT',
            ].contains(error['code'])) {
              final seconds = asInt(
                error['retryAfterSeconds'],
                fallback: 1,
              ).clamp(1, 86400);
              retryAfter = Duration(seconds: seconds);
              unawaited(
                socket.close(
                  WebSocketStatus.normalClosure,
                  'gateway temporarily unavailable',
                ),
              );
              return;
            }
          }
          // Invalid private identities are rejected before dispatch, without
          // turning a malformed authentication frame into a UI exception.
          final messageUserId = parseInt64(decoded['userId']);
          if (decoded['op'] == 'authenticated') {
            if (!_authenticationRequested ||
                messageUserId == null ||
                messageUserId <= 0 ||
                (_expectedUserId != null && messageUserId != _expectedUserId)) {
              return;
            }
            _expectedUserId ??= messageUserId;
            _authenticated = true;
            _reconcileSubscriptions();
            _reconcileC2c();
          }
          if (decoded['op'] == 'order.result' ||
              decoded['op'] == 'order.error') {
            final commandId = asString(decoded['id']);
            final pending = _pendingTradingCommands.remove(commandId);
            if (pending != null) {
              pending.timer.cancel();
              if (!pending.completer.isCompleted) {
                if (decoded['op'] == 'order.result') {
                  pending.completer.complete(asMap(decoded['data']));
                } else {
                  final body = asMap(decoded['data']);
                  final status = parseInt64(body['httpStatus']) ?? 409;
                  final errorText = asString(decoded['error']);
                  final message =
                      errorText.isNotEmpty
                          ? errorText
                          : asString(body['message']).isNotEmpty
                              ? asString(body['message'])
                              : 'Order command failed';
                  pending.completer.completeError(
                    ApiException(status, message, fromGateway: true),
                  );
                }
              }
            }
            return;
          }
          if (asString(decoded['channel']).startsWith('c2c.')) {
            if (_authenticated &&
                _c2cOwner == _expectedUserId &&
                _c2cOwner != null &&
                (decoded['userId'] == null ||
                    messageUserId == _expectedUserId) &&
                (decoded['channel'] == 'c2c.inbox' ||
                    decoded['op'] == 'c2c.error' ||
                    asMap(decoded['data'])['conversationId'] ==
                        _c2cConversation)) {
              if (decoded['op'] == 'c2c.error') {
                _c2cInstalled = false;
                _c2cInstalledConversation = null;
              }
              _c2cEvents.add(decoded);
            }
            return;
          }
          if (_isPrivate(decoded) &&
              (!_authenticated ||
                  messageUserId == null ||
                  messageUserId <= 0 ||
                  _expectedUserId == null ||
                  messageUserId != _expectedUserId)) {
            return;
          }
          onEvent(decoded);
        } catch (error) {
          onError(error);
        }
      },
      onError: (Object error) {
        if (generation == _connectionGeneration) onError(error);
      },
      onDone: () {
        if (generation != _connectionGeneration) return;
        _closeCode = socket.closeCode;
        _applicationHeartbeat?.cancel();
        _applicationHeartbeat = null;
        _socket = null;
        _subscription = null;
        _authenticated = false;
        _failPendingTradingCommands(
          StateError('WebSocket disconnected before command completed'),
        );
        _installed.clear();
        _c2cInstalled = false;
        _c2cInstalledConversation = null;
        if (!_closing) onDone?.call();
      },
      cancelOnError: false,
    );
    if (_authenticationRequested) {
      socket.add(
        jsonEncode({'op': 'authenticate', 'id': 'auth', 'token': accessToken}),
      );
    }
  }

  void subscribeDefaults({
    String symbol = 'BTC-USDT',
    String period = '1m',
    String? productLine,
  }) {
    subscribe('depth', symbol: symbol, productLine: productLine, depth: 20);
    subscribe('trades', symbol: symbol, productLine: productLine);
    subscribe(
      'candles',
      symbol: symbol,
      period: period,
      productLine: productLine,
    );
    subscribe('orders', productLine: productLine);
    subscribe('triggerOrders', productLine: productLine);
    subscribe('accountState', productLine: productLine);
    subscribe('executionReports', productLine: productLine);
    subscribe('positions', productLine: productLine);
    subscribe('accountRisk', productLine: productLine);
    subscribe('positionRisk', productLine: productLine);
  }

  void subscribe(
    String channel, {
    String? symbol,
    String? period,
    String? productLine,
    int? depth,
  }) {
    final command = <String, Object?>{'channel': channel};
    if (symbol != null) command['symbol'] = symbol;
    if (period != null) command['period'] = period;
    if (productLine != null && productLine.isNotEmpty) {
      command['productLine'] = productLine;
    }
    if (depth != null) command['depth'] = depth;
    _desired['$productLine:$channel:${symbol ?? '*'}:${period ?? ''}'] =
        command;
    _reconcileSubscriptions();
  }

  Future<void> close() async {
    _connectionGeneration++;
    await _closeCurrent();
    if (!_c2cEvents.isClosed) {
      await _c2cEvents.close();
    }
  }

  Future<void> _closeCurrent() async {
    _closing = true;
    _applicationHeartbeat?.cancel();
    _applicationHeartbeat = null;
    final subscription = _subscription;
    final socket = _socket;
    _subscription = null;
    _socket = null;
    _authenticated = false;
    _authenticationRequested = false;
    _expectedUserId = null;
    _failPendingTradingCommands(
      StateError('WebSocket closed before command completed'),
    );
    _installed.clear();
    _c2cInstalled = false;
    _c2cInstalledConversation = null;
    await subscription?.cancel();
    await socket?.close();
    _closing = false;
  }
}

class _PendingWsCommand {
  _PendingWsCommand(this.completer, this.timer);

  final Completer<Map<String, dynamic>> completer;
  final Timer timer;
}
