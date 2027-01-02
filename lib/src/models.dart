import 'dart:math' as math;

enum ProductMode {
  spot('现货', 'SPOT'),
  linear('U本位永续', 'LINEAR_PERPETUAL'),
  inverse('币本位永续', 'INVERSE_PERPETUAL'),
  linearDelivery('U本位交割', 'LINEAR_DELIVERY'),
  inverseDelivery('币本位交割', 'INVERSE_DELIVERY'),
  option('期权', 'VANILLA_OPTION');

  const ProductMode(this.label, this.contractType);

  final String label;
  final String contractType;

  bool get isSpot => this == ProductMode.spot;
  // All six products expose owner-bound committed order and trigger receipts.
  bool get tracksSingleOrderIntent => true;
  bool get tracksTriggerIntent => true;
  bool get isPerpetual =>
      this == ProductMode.linear || this == ProductMode.inverse;
  bool get isDelivery =>
      this == ProductMode.linearDelivery || this == ProductMode.inverseDelivery;
  bool get isOption => this == ProductMode.option;
  bool get isExpiring => isDelivery || isOption;
  bool get isDerivative => !isSpot;

  String get contractLabel {
    return switch (this) {
      ProductMode.spot => '现货',
      ProductMode.linear || ProductMode.inverse => '永续',
      ProductMode.linearDelivery || ProductMode.inverseDelivery => '交割',
      ProductMode.option => '期权',
    };
  }

  String get accountType {
    return switch (this) {
      ProductMode.spot => 'SPOT',
      ProductMode.linear => 'USDT_PERPETUAL',
      ProductMode.inverse => 'COIN_PERPETUAL',
      ProductMode.linearDelivery => 'USDT_DELIVERY',
      ProductMode.inverseDelivery => 'COIN_DELIVERY',
      ProductMode.option => 'OPTION',
    };
  }

  String get productLine {
    return switch (this) {
      ProductMode.spot => 'SPOT',
      ProductMode.linear => 'LINEAR_PERPETUAL',
      ProductMode.inverse => 'INVERSE_PERPETUAL',
      ProductMode.linearDelivery => 'LINEAR_DELIVERY',
      ProductMode.inverseDelivery => 'INVERSE_DELIVERY',
      ProductMode.option => 'OPTION',
    };
  }
}

enum ValuationCurrency {
  usdt('USDT', ''),
  usd('USD', '\$'),
  cny('CNY', '¥');

  const ValuationCurrency(this.code, this.symbol);

  final String code;
  final String symbol;

  static ValuationCurrency fromCode(String value) {
    final normalized = value.trim().toUpperCase();
    return ValuationCurrency.values.firstWhere(
      (currency) => currency.code == normalized,
      orElse: () => ValuationCurrency.usdt,
    );
  }
}

enum ClientTheme {
  dark('经典石墨', 'dark'),
  light('明亮晨光', 'light'),
  ocean('深海蓝', 'ocean'),
  forest('森林绿', 'forest'),
  dusk('暮光紫', 'dusk'),
  sand('暖沙色', 'sand');

  const ClientTheme(this.label, this.code);

  final String label;
  final String code;

  bool get isLight => this == ClientTheme.light || this == ClientTheme.sand;

  static ClientTheme fromCode(String value) {
    return ClientTheme.values.firstWhere(
      (theme) => theme.code == value.trim().toLowerCase(),
      orElse: () => ClientTheme.dark,
    );
  }
}

enum ClientLanguage {
  zhHans('简体中文', 'zh'),
  en('English', 'en'),
  zhHant('繁體中文', 'zh-TW'),
  es('Español', 'es'),
  fr('Français', 'fr'),
  de('Deutsch', 'de'),
  pt('Português (Brasil)', 'pt'),
  ru('Русский', 'ru'),
  ar('العربية', 'ar'),
  ja('日本語', 'ja'),
  ko('한국어', 'ko'),
  hi('हिन्दी', 'hi');

  const ClientLanguage(this.label, this.code);

  final String label;
  final String code;
  String get contentLocale => switch (this) {
    ClientLanguage.zhHans => 'zh-CN',
    ClientLanguage.zhHant => 'zh-TW',
    ClientLanguage.en => 'en-US',
    ClientLanguage.es => 'es-ES',
    ClientLanguage.fr => 'fr-FR',
    ClientLanguage.de => 'de-DE',
    ClientLanguage.pt => 'pt-BR',
    ClientLanguage.ru => 'ru-RU',
    ClientLanguage.ar => 'ar-SA',
    ClientLanguage.ja => 'ja-JP',
    ClientLanguage.ko => 'ko-KR',
    ClientLanguage.hi => 'hi-IN',
  };

  static ClientLanguage fromCode(String value) {
    return ClientLanguage.values.firstWhere(
      (language) =>
          language.code.toLowerCase() == value.trim().toLowerCase() ||
          language.contentLocale.toLowerCase() == value.trim().toLowerCase(),
      orElse: () => ClientLanguage.zhHans,
    );
  }
}

const productAccountTypes = [
  'FUNDING',
  'SPOT',
  'USDT_PERPETUAL',
  'COIN_PERPETUAL',
  'USDT_DELIVERY',
  'COIN_DELIVERY',
  'OPTION',
];

String productAccountLabel(String type) {
  return switch (type) {
    'FUNDING' => '资金与现货',
    'SPOT' => '现货',
    'USDT_PERPETUAL' => 'U本位永续',
    'COIN_PERPETUAL' => '币本位永续',
    'USDT_DELIVERY' => 'U本位交割',
    'COIN_DELIVERY' => '币本位交割',
    'OPTION' => '期权',
    _ => type,
  };
}

String positionModeLabel(String mode) {
  return mode == 'HEDGE' ? '双向持仓' : '净仓';
}

String positionSideLabel(String side) {
  return switch (side) {
    'LONG' => '多仓',
    'SHORT' => '空仓',
    _ => '净仓',
  };
}

String triggerTypeLabel(String type) {
  return switch (type) {
    'TAKE_PROFIT' => '止盈',
    'STOP_LOSS' => '止损',
    'TRAILING_STOP' => '追踪止损',
    _ => type,
  };
}

String triggerCloseLabel(String side, String positionSide) {
  if (positionSide == 'LONG') return '平多';
  if (positionSide == 'SHORT') return '平空';
  return side == 'BUY' ? '买入平仓' : '卖出平仓';
}

String algoTypeLabel(String type) {
  return switch (type) {
    'TWAP' => 'TWAP',
    'ICEBERG' => '冰山',
    _ => type,
  };
}

String orderTypeLabel(String type) {
  return switch (type) {
    'LIMIT' => '限价单',
    'MARKET' => '市价单',
    _ => type,
  };
}

const bboPriceModes = [
  'OPPONENT_1',
  'OPPONENT_5',
  'SAME_SIDE_1',
  'SAME_SIDE_5',
];

String bboPriceModeLabel(String mode) => switch (mode) {
  'OPPONENT_1' => '对手价 1',
  'OPPONENT_5' => '对手价 5',
  'SAME_SIDE_1' => '同向价 1',
  'SAME_SIDE_5' => '同向价 5',
  _ => mode,
};

void validateOrderPolicy(String type, String tif, bool postOnly, String? bbo) {
  if (!['LIMIT', 'MARKET', 'MARKET_TO_LIMIT', 'PEGGED'].contains(type) ||
      !['GTC', 'IOC', 'FOK', 'GTX', 'GTD', 'DAY'].contains(tif)) {
    throw const FormatException('请选择有效的委托方式');
  }
  if (type == 'MARKET' &&
      (!['IOC', 'FOK'].contains(tif) || postOnly || bbo != null)) {
    throw const FormatException('市价单仅支持 IOC/FOK，不能使用只挂单或 BBO');
  }
  if (postOnly && !['GTC', 'GTX', 'GTD', 'DAY'].contains(tif)) {
    throw const FormatException('只挂单不能与 IOC/FOK 同时使用');
  }
  if (bbo != null && !bboPriceModes.contains(bbo)) {
    throw const FormatException('请选择有效的 BBO 定价方式');
  }
}

String timeInForceLabel(String type) {
  return switch (type) {
    'GTC' => 'GTC',
    'IOC' => 'IOC',
    'FOK' => 'FOK',
    'GTX' => 'Post Only',
    _ => type,
  };
}

String marginModeLabel(String type) {
  return switch (type) {
    'CROSS' => '全仓',
    'ISOLATED' => '逐仓',
    _ => type,
  };
}

double? fallbackPriceFor(Instrument instrument) {
  final symbol = (instrument.underlyingSymbol ?? instrument.symbol).replaceAll(
    '-SPOT',
    '',
  );
  if (symbol.startsWith('BTC-USDT') || symbol.startsWith('BTC-USD')) {
    return 61418.6;
  }
  if (symbol.startsWith('ETH-USDT') || symbol.startsWith('ETH-USD')) {
    return 1735.71;
  }
  if (symbol.startsWith('SOL-USDT') || symbol.startsWith('SOL-USD')) {
    return 79.44;
  }
  return switch (symbol) {
    'BTC-USDT' => 61418.6,
    'BTC-USDC' => 61365.0,
    'ETH-USDT' => 1735.71,
    'ETH-USDC' => 1734.30,
    'SOL-USDT' => 79.44,
    'XAUT-USDT' => 4147.77,
    _ => null,
  };
}

const _productionGatewayBaseUrl = 'https://ex-api.tokdou.com';
const _productionWebsocketUrl = 'wss://ex-api.tokdou.com/ws/v1';

class AppConfig {
  const AppConfig({
    this.publicWebBaseUrl = const String.fromEnvironment(
      'SURPRISING_WEB_URL',
      defaultValue: 'https://ex.tokdou.com',
    ),
    this.gatewayBaseUrl = const String.fromEnvironment(
      'SURPRISING_GATEWAY_URL',
      defaultValue: _productionGatewayBaseUrl,
    ),
    this.websocketUrl = const String.fromEnvironment(
      'SURPRISING_WEBSOCKET_URL',
      defaultValue: _productionWebsocketUrl,
    ),
    this.localWebSocketUserFallback = const bool.fromEnvironment(
      'SURPRISING_WS_QUERY_USER_ID',
      defaultValue: false,
    ),
  });

  final String gatewayBaseUrl;
  final String publicWebBaseUrl;
  final String websocketUrl;
  final bool localWebSocketUserFallback;
}

class AuthUser {
  const AuthUser({
    required this.userId,
    required this.username,
    this.displayName,
    required this.email,
    required this.status,
  });

  final int userId;
  final String username;
  final String? displayName;
  String get name =>
      displayName?.trim().isNotEmpty == true ? displayName! : username;
  final String email;
  final String status;

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'username': username,
      'displayName': displayName,
      'email': email,
      'status': status,
    };
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      userId: requireInt64(json['userId'], 'userId'),
      displayName: nullableString(json['displayName']),
      email: asString(json['email']),
      username: asString(
        json['username'],
        fallback: asString(json['email'], fallback: '账户'),
      ),
      status: asString(json['status'], fallback: 'ACTIVE'),
    );
  }
}

class LoginChallenge implements Exception {
  LoginChallenge.fromJson(Map<String, dynamic> json)
    : token = asString(json['challengeToken']),
      expiresAt = DateTime.parse(asString(json['expiresAt'])),
      methods = asList(json['methods']).map(asMap).toList() {
    if (token.isEmpty ||
        methods.isEmpty ||
        methods.any((m) => !['EMAIL', 'PHONE', 'TOTP'].contains(m['type']))) {
      throw const FormatException('不支持的登录验证方式');
    }
  }
  final String token;
  final DateTime expiresAt;
  final List<Map<String, dynamic>> methods;
  bool get expired => !expiresAt.isAfter(DateTime.now());
}

class OperatingAccount {
  const OperatingAccount({
    required this.userId,
    required this.parent,
    this.name,
    this.status,
    this.permissions,
  });

  final int userId;
  final bool parent;
  final String? name;
  final String? status;
  final String? permissions;

  factory OperatingAccount.fromJson(Map<String, dynamic> json) {
    final id = requireInt64(json['userId'], 'operatingAccount.userId');
    if (id <= 0 || json['parent'] is! bool) {
      throw const FormatException('操作账户响应不完整');
    }
    return OperatingAccount(
      userId: id,
      parent: json['parent'] == true,
      name: nullableString(json['displayName']) ?? nullableString(json['username']),
      status: nullableString(json['subAccountStatus']),
      permissions: nullableString(json['subAccountPermissions']),
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'parent': parent,
    'displayName': name,
    'subAccountStatus': status,
    'subAccountPermissions': permissions,
  };
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    this.requiresEmailVerification = false,
    this.sessionExpiresAt,
    this.operatingAccount,
  });

  final AuthUser user;
  final OperatingAccount? operatingAccount;
  int get operatingUserId => operatingAccount?.userId ?? user.userId;
  bool get isSubAccount => operatingUserId != user.userId;

  /// /auth/session and switch responses do not reissue the login token.
  AuthSession withServerSession(AuthSession response) {
    if (response.user.userId != user.userId) {
      throw const FormatException('登录主体不匹配');
    }
    final operating = response.operatingAccount;
    if (operating != null &&
        operating.parent != (operating.userId == response.user.userId)) {
      throw const FormatException('操作账户主体不匹配');
    }
    return AuthSession(
      user: response.user,
      accessToken: accessToken,
      sessionExpiresAt: sessionExpiresAt,
      operatingAccount: response.operatingAccount,
    );
  }

  /// 网关签发的唯一会话令牌（JWT）。是否有效只由网关的会话决定：
  /// 7 天滑动有效期，没有刷新令牌，失效后重新登录。
  final String accessToken;
  final bool requiresEmailVerification;

  /// 登录时给出的令牌上限，不代表会话到期时间（会话是滑动有效期）。
  final DateTime? sessionExpiresAt;

  Map<String, dynamic> toJson() {
    return {
      'user': user.toJson(),
      if (operatingAccount != null) 'operatingAccount': operatingAccount!.toJson(),
      'accessToken': accessToken,
      'requiresEmailVerification': requiresEmailVerification,
      if (sessionExpiresAt != null)
        'sessionExpiresAt': sessionExpiresAt!.toUtc().toIso8601String(),
    };
  }

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      user: AuthUser.fromJson(asMap(json['user'])),
      operatingAccount: json['operatingAccount'] == null
          ? null
          : OperatingAccount.fromJson(asMap(json['operatingAccount'])),
      accessToken: asString(json['accessToken']),
      requiresEmailVerification: json['requiresEmailVerification'] == true,
      sessionExpiresAt: asNullableDateTime(json['sessionExpiresAt']),
    );
  }
}

class Instrument {
  const Instrument({
    this.instrumentId = '',
    this.lastPrice,
    this.change24h,
    this.volume24h,
    required this.symbol,
    required this.instrumentType,
    required this.contractType,
    required this.baseAsset,
    required this.quoteAsset,
    required this.settleAsset,
    required this.priceTickUnits,
    required this.quantityStepUnits,
    required this.pricePrecision,
    required this.quantityPrecision,
    required this.maxLeveragePpm,
    required this.status,
    this.expiryTime,
    this.deliveryTime,
    this.underlyingSymbol,
    this.underlyingInstrumentId,
    this.underlyingProductLine,
    this.strikePriceUnits,
    this.optionType,
    this.optionExerciseStyle,
    this.settlementMethod,
    this.changeId,
    this.notionalMultiplierUnits,
    this.settleScaleUnits,
    this.baseScaleUnits,
    this.quoteScaleUnits,
    this.minQuantitySteps,
    this.maxQuantitySteps,
    this.minNotionalUnits,
    this.maxNotionalUnits,
  });

  final String instrumentId;
  final double? lastPrice;
  final double? change24h;
  final double? volume24h;
  final String symbol;
  final String instrumentType;
  final String contractType;
  final String baseAsset;
  final String quoteAsset;
  final String settleAsset;
  final int priceTickUnits;
  final int quantityStepUnits;
  final int pricePrecision;
  final int quantityPrecision;
  final int maxLeveragePpm;
  final String status;
  final DateTime? expiryTime;
  final DateTime? deliveryTime;
  final String? underlyingSymbol;
  final String? underlyingInstrumentId;
  final String? underlyingProductLine;
  final int? strikePriceUnits;
  final String? optionType;
  final String? optionExerciseStyle;
  final String? settlementMethod;
  final int? changeId;
  final int? notionalMultiplierUnits;
  final int? settleScaleUnits;
  final int? baseScaleUnits;
  final int? quoteScaleUnits;
  final int? minQuantitySteps;
  final int? maxQuantitySteps;
  final int? minNotionalUnits;
  final int? maxNotionalUnits;

  factory Instrument.empty(ProductMode mode) {
    return Instrument(
      symbol: '',
      instrumentType: 'UNKNOWN',
      contractType: mode.contractType,
      baseAsset: '',
      quoteAsset: '',
      settleAsset: '',
      priceTickUnits: 0,
      quantityStepUnits: 0,
      pricePrecision: 0,
      quantityPrecision: 0,
      maxLeveragePpm: 0,
      status: 'UNAVAILABLE',
    );
  }

  ProductMode get mode => ProductMode.values.firstWhere(
    (mode) => mode.contractType == contractType,
    orElse: () => throw const FormatException('未知合约产品类型'),
  );

  bool get isSpot => mode.isSpot;
  bool get isDerivative => mode.isDerivative;
  bool get isPerpetual => mode.isPerpetual;
  bool get isDelivery => mode.isDelivery;
  bool get isOption => mode.isOption;
  bool get isExpiring => mode.isExpiring;
  String get contractLabel => mode.contractLabel;

  static const Duration preExpiryCloseOnlyWindow = Duration(minutes: 10);

  bool isInPreExpiryCloseOnlyWindow({DateTime? now}) {
    if (!isExpiring || expiryTime == null) return false;
    final current = now ?? DateTime.now().toUtc();
    return expiryTime!.isAfter(current) &&
        !current.isBefore(expiryTime!.subtract(preExpiryCloseOnlyWindow));
  }

  bool canPlaceOrder({required bool reduceOnly}) {
    if (isInPreExpiryCloseOnlyWindow()) {
      return status == 'TRADING' && reduceOnly;
    }
    return isOption
        ? status == 'TRADING' &&
              expiryTime != null &&
              expiryTime!.isAfter(DateTime.now().toUtc())
        : status == 'TRADING' ||
              (isDelivery && status == 'SETTLING' && reduceOnly);
  }

  /// Conditional protection cannot be introduced during settlement or after expiry.
  bool canPlaceTrigger({DateTime? now}) =>
      isDerivative &&
      status == 'TRADING' &&
      (!isExpiring ||
          (expiryTime != null &&
              expiryTime!.isAfter(now ?? DateTime.now().toUtc())));

  bool effectiveReduceOnly({
    required bool reduceOnly,
    required String side,
    required String positionMode,
    required String positionSide,
  }) =>
      reduceOnly ||
      (isExpiring &&
          positionMode == 'HEDGE' &&
          ((positionSide == 'LONG' && side == 'SELL') ||
              (positionSide == 'SHORT' && side == 'BUY')));

  String get displayName => symbol.replaceAll('-SPOT', '');

  double? get strikePrice {
    final units = strikePriceUnits;
    if (units == null || quoteScaleUnits == null || quoteScaleUnits! <= 0) {
      return null;
    }
    return units / quoteScaleUnits!;
  }

  double priceFromTicks(int ticks) {
    final scale = quoteScaleUnits;
    return scale == null || scale <= 0
        ? double.nan
        : (BigInt.from(ticks) * BigInt.from(priceTickUnits)).toDouble() / scale;
  }

  /// A submitted price must match the declared quote scale and tick exactly.
  int? priceTicksFromText(String price) =>
      decimalIncrement(price, priceTickUnits, scaleUnits: quoteScaleUnits ?? 0);

  int ticksFromPrice(double price) {
    if (isSpot) {
      final ticks = priceTicksFromText('$price');
      if (ticks == null || ticks <= 0) {
        throw const FormatException('价格精度未就绪或价格不符合步长');
      }
      return ticks;
    }
    // Display/reference conversion only. Submitted orders use priceTicksFromText.
    final scale = quoteScaleUnits;
    if (scale == null ||
        scale <= 0 ||
        priceTickUnits <= 0 ||
        !price.isFinite ||
        price <= 0) {
      return 0;
    }
    return (price * scale / priceTickUnits).round();
  }

  factory Instrument.fromJson(Map<String, dynamic> json) {
    final contractType = requireString(json['contractType'], 'contractType');
    final product = ProductMode.values
        .where((mode) => mode.contractType == contractType)
        .firstOrNull;
    if (product == null) throw const FormatException('未知合约产品类型');
    final expectedType = product.isSpot
        ? 'SPOT'
        : product.isOption
        ? 'OPTION'
        : product.isDelivery
        ? 'DELIVERY'
        : 'PERPETUAL';
    final instrumentType = json['instrumentType'] == null
        ? expectedType
        : requireString(json['instrumentType'], 'instrumentType');
    if (instrumentType != expectedType ||
        (json['productLine'] != null &&
            json['productLine'] != product.productLine)) {
      throw const FormatException('合约产品类型不一致');
    }
    double? number(String key) {
      final value = double.tryParse(asString(json[key]));
      return value != null && value.isFinite ? value : null;
    }

    return Instrument(
      instrumentId: asString(json['instrumentId']),
      lastPrice: number('lastPrice'),
      change24h:
          number('change24h') ??
          (number('change24hPpm') == null
              ? null
              : number('change24hPpm')! / 10000),
      volume24h: number('volume24h'),
      symbol: asString(json['symbol']),
      instrumentType: instrumentType,
      contractType: contractType,
      baseAsset: asString(json['baseAsset']),
      quoteAsset: asString(json['quoteAsset']),
      settleAsset: asString(json['settleAsset']),
      priceTickUnits:
          nullableInt64(json['priceTickUnits'], 'priceTickUnits') ?? 0,
      quantityStepUnits:
          nullableInt64(json['quantityStepUnits'], 'quantityStepUnits') ?? 0,
      pricePrecision: asInt(json['pricePrecision'], fallback: 2),
      quantityPrecision: asInt(json['quantityPrecision'], fallback: 0),
      maxLeveragePpm:
          nullableInt64(json['maxLeveragePpm'], 'maxLeveragePpm') ?? 0,
      status: asString(json['status'], fallback: 'UNAVAILABLE'),
      expiryTime: asNullableDateTime(json['expiryTime']),
      deliveryTime: asNullableDateTime(json['deliveryTime']),
      underlyingSymbol: nullableString(json['underlyingSymbol']),
      underlyingInstrumentId: nullableString(json['underlyingInstrumentId']),
      underlyingProductLine: nullableString(json['underlyingProductLine']),
      strikePriceUnits: nullableInt64(
        json['strikePriceUnits'],
        'strikePriceUnits',
      ),
      optionType: nullableString(json['optionType']),
      optionExerciseStyle: nullableString(json['optionExerciseStyle']),
      settlementMethod: nullableString(json['settlementMethod']),
      changeId: nullableInt64(json['changeId'], 'changeId'),
      notionalMultiplierUnits: nullableInt64(
        json['notionalMultiplierUnits'],
        'notionalMultiplierUnits',
      ),
      settleScaleUnits: nullableInt64(
        json['settleScaleUnits'],
        'settleScaleUnits',
      ),
      baseScaleUnits: nullableInt64(json['baseScaleUnits'], 'baseScaleUnits'),
      quoteScaleUnits: nullableInt64(
        json['quoteScaleUnits'],
        'quoteScaleUnits',
      ),
      minQuantitySteps: nullableInt64(
        json['minQuantitySteps'],
        'minQuantitySteps',
      ),
      maxQuantitySteps: nullableInt64(
        json['maxQuantitySteps'],
        'maxQuantitySteps',
      ),
      minNotionalUnits: nullableInt64(
        json['minNotionalUnits'],
        'minNotionalUnits',
      ),
      maxNotionalUnits: nullableInt64(
        json['maxNotionalUnits'],
        'maxNotionalUnits',
      ),
    );
  }
}

class OrderBookLevel {
  const OrderBookLevel({
    required this.priceTicks,
    required this.quantitySteps,
    required this.orderCount,
  });

  final int priceTicks;
  final int quantitySteps;
  final int orderCount;

  factory OrderBookLevel.fromJson(Map<String, dynamic> json) {
    final price = requireInt64(json['priceTicks'], 'priceTicks');
    final quantity = requireInt64(json['quantitySteps'], 'quantitySteps');
    final count = nullableInt64(json['orderCount'], 'orderCount') ?? 0;
    if (price <= 0 || quantity < 0 || count < 0) {
      throw const FormatException('盘口价格、数量或委托数无效');
    }
    return OrderBookLevel(
      priceTicks: price,
      quantitySteps: quantity,
      orderCount: count,
    );
  }
}

class OrderBook {
  const OrderBook({
    required this.symbol,
    required this.sequence,
    required this.bids,
    required this.asks,
  });

  final String symbol;
  final int sequence;
  final List<OrderBookLevel> bids;
  final List<OrderBookLevel> asks;

  factory OrderBook.empty(String symbol) {
    return OrderBook(
      symbol: symbol,
      sequence: 0,
      bids: const [],
      asks: const [],
    );
  }

  factory OrderBook.fromJson(Map<String, dynamic> json) {
    List<OrderBookLevel> levels(String side) {
      final byPrice = <int, OrderBookLevel>{};
      final rawLevels = json[side];
      if (rawLevels is! List) throw FormatException('$side 缺失或无效');
      for (final raw in rawLevels) {
        if (raw is! Map<String, dynamic>) throw FormatException('$side 档位无效');
        final level = OrderBookLevel.fromJson(raw);
        if (byPrice.containsKey(level.priceTicks)) {
          throw const FormatException('盘口价格档重复');
        }
        if (level.priceTicks > 0 && level.quantitySteps > 0) {
          byPrice[level.priceTicks] = level;
        }
      }
      final sorted = byPrice.values.toList()
        ..sort(
          (a, b) => side == 'bids'
              ? b.priceTicks.compareTo(a.priceTicks)
              : a.priceTicks.compareTo(b.priceTicks),
        );
      return sorted.take(50).toList();
    }

    final sequence = requireInt64(json['sequence'], 'sequence');
    if (sequence < 0) throw const FormatException('盘口序列无效');
    return OrderBook(
      symbol: asString(json['symbol']),
      sequence: sequence,
      bids: levels('bids'),
      asks: levels('asks'),
    );
  }
}

OrderBook fallbackOrderBook(Instrument instrument) {
  final midPrice = fallbackPriceFor(instrument) ?? 100;
  final midTicks = instrument.ticksFromPrice(midPrice);
  const askSizes = [58, 4039, 266, 12, 12110, 320, 86];
  const bidSizes = [12, 12, 13, 12, 12, 44, 120];
  return OrderBook(
    symbol: instrument.symbol,
    sequence: 1,
    asks: [
      for (var i = 0; i < askSizes.length; i++)
        OrderBookLevel(
          priceTicks: midTicks + i + 1,
          quantitySteps: askSizes[i],
          orderCount: 1 + i,
        ),
    ],
    bids: [
      for (var i = 0; i < bidSizes.length; i++)
        OrderBookLevel(
          priceTicks: midTicks - i - 1,
          quantitySteps: bidSizes[i],
          orderCount: 1 + i,
        ),
    ],
  );
}

class Candle {
  const Candle({
    required this.openTime,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  final DateTime openTime;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  int get timeMillis => openTime.millisecondsSinceEpoch;

  factory Candle.fromJson(Map<String, dynamic> json) {
    final time = json['openTime'];
    final parsedTime = time is String ? DateTime.tryParse(time) : null;
    if (parsedTime == null) throw const FormatException('K 线时间无效');
    final open = requireFiniteDouble(json['openPrice'], 'openPrice');
    final high = requireFiniteDouble(json['highPrice'], 'highPrice');
    final low = requireFiniteDouble(json['lowPrice'], 'lowPrice');
    final close = requireFiniteDouble(json['closePrice'], 'closePrice');
    final volume = requireFiniteDouble(json['baseVolume'], 'baseVolume');
    if (open < 0 ||
        low < 0 ||
        close < 0 ||
        high < low ||
        high < open ||
        high < close ||
        low > open ||
        low > close ||
        volume < 0) {
      throw const FormatException('K 线价格或成交量无效');
    }
    return Candle(
      openTime: parsedTime,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
    );
  }
}

class PrimaryAuthenticationContext {
  const PrimaryAuthenticationContext({
    required this.passwordRequired,
    required this.reauthenticationRequired,
    this.authenticatedUntil,
  });
  final bool passwordRequired;
  final bool reauthenticationRequired;
  final DateTime? authenticatedUntil;

  factory PrimaryAuthenticationContext.fromJson(Map<String, dynamic> value) {
    if (value['passwordRequired'] is! bool ||
        value['reauthenticationRequired'] is! bool) {
      throw const FormatException('安全身份资料暂不可用');
    }
    final until = value['authenticatedUntil'];
    final parsed = until is String ? DateTime.tryParse(until) : null;
    if ((until != null && parsed == null) ||
        (value['passwordRequired'] == false &&
            value['reauthenticationRequired'] == false &&
            parsed == null)) {
      throw const FormatException('安全身份资料暂不可用');
    }
    return PrimaryAuthenticationContext(
      passwordRequired: value['passwordRequired'] as bool,
      reauthenticationRequired: value['reauthenticationRequired'] as bool,
      authenticatedUntil: parsed,
    );
  }
}

class ProductBalance {
  const ProductBalance({
    required this.accountType,
    required this.asset,
    required this.availableUnits,
    required this.lockedUnits,
    required this.equityUnits,
    this.scaleUnits,
  });

  final String accountType;
  final String asset;
  final int availableUnits;
  final int lockedUnits;
  final int equityUnits;
  final int? scaleUnits;

  bool get hasScale =>
      scaleUnits != null && RegExp(r'^10*$').hasMatch('$scaleUnits');
  double? _amount(int units) => hasScale ? units / scaleUnits! : null;
  double? get available => _amount(availableUnits);
  double? get locked => _amount(lockedUnits);
  double? get equity => _amount(equityUnits);

  factory ProductBalance.fromJson(
    Map<String, dynamic> json, {
    int? scaleUnits,
  }) {
    final accountType = requireString(json['accountType'], 'accountType');
    if (!productAccountTypes.contains(accountType)) {
      throw const FormatException('未知资金账户类型');
    }
    return ProductBalance(
      accountType: accountType,
      asset: requireString(json['asset'], 'asset'),
      availableUnits: requireInt64(json['availableUnits'], 'availableUnits'),
      lockedUnits: requireInt64(json['lockedUnits'], 'lockedUnits'),
      equityUnits: requireInt64(json['equityUnits'], 'equityUnits'),
      scaleUnits: scaleUnits,
    );
  }
}

class Position {
  const Position({
    required this.symbol,
    required this.marginMode,
    required this.positionSide,
    required this.signedQuantitySteps,
    required this.entryPriceTicks,
    required this.realizedPnlUnits,
    this.instrumentId = '',
    this.marginAsset = '',
    this.positionMarginUnits,
  });

  final String symbol;
  final String marginMode;
  final String positionSide;
  final int signedQuantitySteps;
  final int entryPriceTicks;
  final int? realizedPnlUnits;
  final String instrumentId;
  final String marginAsset;
  final int? positionMarginUnits;

  bool get isLong => signedQuantitySteps >= 0;

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      symbol: asString(json['symbol']),
      marginMode: asString(json['marginMode'], fallback: 'CROSS'),
      positionSide: asString(json['positionSide'], fallback: 'NET'),
      signedQuantitySteps: requireInt64(
        json['signedQuantitySteps'],
        'signedQuantitySteps',
      ),
      entryPriceTicks: requireInt64(json['entryPriceTicks'], 'entryPriceTicks'),
      realizedPnlUnits: nullableInt64(
        json['realizedPnlUnits'],
        'realizedPnlUnits',
      ),
      instrumentId: asString(json['instrumentId']),
      marginAsset: asString(json['marginAsset']),
      positionMarginUnits: nullableInt64(
        json['positionMarginUnits'],
        'positionMarginUnits',
      ),
    );
  }
}

/// Fixed cancellation targets and confirmed progress, not live order state.
class CancellationBatch {
  CancellationBatch(this.key, List<int> orderIds)
    : orderIds = List.unmodifiable(orderIds) {
    if (key.isEmpty ||
        key.length > 64 ||
        orderIds.isEmpty ||
        orderIds.length > 50 ||
        orderIds.any((id) => id <= 0)) {
      throw const FormatException('批量撤单资料无效');
    }
  }
  final String key;
  final List<int> orderIds;
  Map<String, dynamic> toJson() => {'key': key, 'orderIds': orderIds};
  factory CancellationBatch.fromJson(Map<String, dynamic> json) =>
      CancellationBatch(
        asString(json['key']),
        asList(
          json['orderIds'],
        ).map((value) => requireInt64(value, 'orderId')).toList(),
      );
}

class CancellationPlan {
  CancellationPlan({
    required this.id,
    required List<CancellationBatch> batches,
    this.index = 0,
    this.issued = false,
    this.completed = 0,
    this.failed = 0,
    List<({int orderId, String code})> failures = const [],
    this.instrumentId,
  }) : batches = List.unmodifiable(batches),
       failures = List.unmodifiable(failures) {
    if (id.isEmpty ||
        batches.isEmpty ||
        index < 0 ||
        index > batches.length ||
        completed < 0 ||
        failed < 0 ||
        completed + failed !=
            batches.take(index).fold<int>(0, (n, b) => n + b.orderIds.length) ||
        failures.length != failed ||
        (index == batches.length && issued) ||
        batches.map((b) => b.key).toSet().length != batches.length ||
        batches.expand((b) => b.orderIds).toSet().length !=
            batches.fold<int>(0, (n, b) => n + b.orderIds.length) ||
        failures.any(
          (f) =>
              f.orderId <= 0 ||
              f.code.isEmpty ||
              !batches.take(index).any((b) => b.orderIds.contains(f.orderId)),
        )) {
      throw const FormatException('批量撤单恢复资料无效');
    }
  }
  final String id;
  final String? instrumentId;
  final List<CancellationBatch> batches;
  final int index, completed, failed;
  final bool issued;
  final List<({int orderId, String code})> failures;
  int get requested => batches.fold(0, (n, b) => n + b.orderIds.length);
  CancellationPlan markIssued() => CancellationPlan(
    id: id,
    batches: batches,
    index: index,
    issued: true,
    completed: completed,
    failed: failed,
    failures: failures,
    instrumentId: instrumentId,
  );
  CancellationPlan advance(OrderBatchResult result) {
    final ids = batches[index].orderIds;
    if (result.requested != ids.length ||
        result.results.length != ids.length ||
        result.completed + result.failed != ids.length) {
      throw const FormatException('批量撤单回执不完整');
    }
    final rejected = <({int orderId, String code})>[];
    var applied = 0;
    for (var i = 0; i < ids.length; i++) {
      final item = result.results[i];
      if (item.index != i ||
          item.message.isEmpty ||
          (item.success && item.message != 'NONE') ||
          (!item.success && item.message == 'NONE') ||
          (item.order != null && item.order!.orderId != ids[i])) {
        throw const FormatException('批量撤单回执不匹配');
      }
      if (item.success) {
        applied++;
      } else {
        rejected.add((orderId: ids[i], code: item.message));
      }
    }
    if (result.completed != applied || result.failed != rejected.length) {
      throw const FormatException('批量撤单计数不匹配');
    }
    return CancellationPlan(
      id: id,
      batches: batches,
      index: index + 1,
      issued: false,
      completed: completed + applied,
      failed: failed + rejected.length,
      failures: [...failures, ...rejected],
      instrumentId: instrumentId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'instrumentId': instrumentId,
    'batches': batches.map((b) => b.toJson()).toList(),
    'index': index,
    'issued': issued,
    'completed': completed,
    'failed': failed,
    'failures': failures
        .map((f) => {'orderId': f.orderId, 'code': f.code})
        .toList(),
  };
  factory CancellationPlan.fromJson(Map<String, dynamic> json) =>
      CancellationPlan(
        id: asString(json['id']),
        instrumentId: json['instrumentId'] as String?,
        batches: asList(
          json['batches'],
        ).map((b) => CancellationBatch.fromJson(asMap(b))).toList(),
        index: asInt(json['index']),
        issued: asBool(json['issued']),
        completed: asInt(json['completed']),
        failed: asInt(json['failed']),
        failures: asList(json['failures']).map((f) {
          final row = asMap(f);
          return (
            orderId: requireInt64(row['orderId'], 'orderId'),
            code: asString(row['code']),
          );
        }).toList(),
      );
}

class CancellationSummary {
  const CancellationSummary(
    this.userId,
    this.requested,
    this.completed,
    this.failed,
    this.failures,
  );
  final int userId, requested, completed, failed;
  final List<({int orderId, String code})> failures;
}

/// A persisted submission identity, kept until a receipt or realtime order confirms it.
class PendingTradingOrder {
  const PendingTradingOrder({
    required this.userId,
    required this.product,
    this.commandId,
    this.clientOrderId,
    this.instrumentId,
    this.cancelOrderId,
    this.amendRequestId,
    this.amendOrderId,
    this.cancelPlan,
    this.ocoTakeProfitClientId,
    this.ocoStopLossClientId,
    this.clientTriggerOrderId,
    this.cancelTriggerOrderId,
    this.clientAlgoOrderId,
  });
  final CancellationPlan? cancelPlan;
  final String? amendRequestId;
  final int? amendOrderId;
  final int userId;
  final int? cancelOrderId;
  final ProductMode product;
  final String? commandId, clientOrderId, instrumentId;
  final String? ocoTakeProfitClientId, ocoStopLossClientId;
  final String? clientTriggerOrderId;
  final int? cancelTriggerOrderId;
  final String? clientAlgoOrderId;
}

class OrderModel {
  const OrderModel({
    required this.orderId,
    required this.symbol,
    required this.side,
    required this.orderType,
    required this.timeInForce,
    required this.priceTicks,
    required this.quantitySteps,
    required this.executedQuantitySteps,
    required this.remainingQuantitySteps,
    required this.marginMode,
    required this.positionSide,
    required this.status,
    required this.reduceOnly,
    required this.postOnly,
    this.averagePriceTicks,
    this.executedValueTicks,
    this.cumulativeFeeUnits,
    this.createdAt,
    this.updatedAt,
  });

  final int orderId;
  final String symbol;
  final String side;
  final String orderType;
  final String timeInForce;
  final int priceTicks;
  final int quantitySteps;
  final int executedQuantitySteps;
  final int remainingQuantitySteps;
  final String marginMode;
  final String positionSide;
  final String status;
  final bool reduceOnly;
  final bool postOnly;
  final String? averagePriceTicks;
  final String? executedValueTicks;
  final int? cumulativeFeeUnits;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get fillProgress =>
      quantitySteps <= 0 ||
          executedQuantitySteps < 0 ||
          executedQuantitySteps > quantitySteps
      ? '--'
      : '${(BigInt.from(executedQuantitySteps) * BigInt.from(10000) ~/ BigInt.from(quantitySteps)).toInt() / 100}%';

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    return OrderModel(
      orderId: requireInt64(json['orderId'], 'orderId'),
      symbol: asString(json['symbol']),
      side: asString(json['side']),
      orderType: asString(json['orderType']),
      timeInForce: asString(json['timeInForce']),
      priceTicks: requireInt64(json['priceTicks'], 'priceTicks'),
      quantitySteps: requireInt64(json['quantitySteps'], 'quantitySteps'),
      executedQuantitySteps: requireInt64(
        json['executedQuantitySteps'],
        'executedQuantitySteps',
      ),
      remainingQuantitySteps: requireInt64(
        json['remainingQuantitySteps'],
        'remainingQuantitySteps',
      ),
      marginMode: asString(json['marginMode'], fallback: 'CROSS'),
      positionSide: asString(json['positionSide'], fallback: 'NET'),
      status: asString(json['status']),
      reduceOnly: asBool(json['reduceOnly']),
      postOnly: asBool(json['postOnly']),
      averagePriceTicks: nullableString(json['averagePriceTicks']),
      executedValueTicks: nullableString(json['executedValueTicks']),
      cumulativeFeeUnits: nullableInt64(
        json['cumulativeFeeUnits'],
        'cumulativeFeeUnits',
      ),
      createdAt: orderTimestamp(
        json['createdAtEpochMillis'] ?? json['createdAt'],
      ),
      updatedAt: orderTimestamp(
        json['updatedAtEpochMillis'] ?? json['updatedAt'],
      ),
    );
  }
}

class OpenOrdersPage {
  const OpenOrdersPage({
    required this.orders,
    required this.nextCursor,
    required this.hasMore,
    required this.sort,
    required this.limit,
  });

  final List<OrderModel> orders;
  final String? nextCursor;
  final bool hasMore;
  final String sort;
  final int limit;
}

class TestOrderResult {
  const TestOrderResult({
    required this.accepted,
    required this.instrumentChangeId,
    required this.validationStage,
    required this.estimatedReserveUnits,
    this.rejectReason,
    this.accountType,
    this.asset,
  });

  final bool accepted;
  final String? rejectReason;
  final int instrumentChangeId;
  final String validationStage;
  final String? accountType;
  final String? asset;
  final int estimatedReserveUnits;

  factory TestOrderResult.fromJson(Map<String, dynamic> json) {
    return TestOrderResult(
      accepted: asBool(json['accepted']),
      rejectReason: nullableString(json['rejectReason']),
      instrumentChangeId: requireInt64(
        json['instrumentChangeId'],
        'instrumentChangeId',
      ),
      validationStage: asString(json['validationStage']),
      accountType: nullableString(json['accountType']),
      asset: nullableString(json['asset']),
      estimatedReserveUnits: requireInt64(
        json['estimatedReserveUnits'],
        'estimatedReserveUnits',
      ),
    );
  }
}

class OrderBatchItem {
  const OrderBatchItem({
    required this.index,
    required this.success,
    required this.message,
    this.order,
  });

  final int index;
  final bool success;
  final String message;
  final OrderModel? order;

  factory OrderBatchItem.fromJson(Map<String, dynamic> json) {
    final rawOrder = json['order'];
    return OrderBatchItem(
      index: asInt(json['index']),
      success: asBool(json['success']),
      message: asString(json['message']),
      order: rawOrder == null ? null : OrderModel.fromJson(asMap(rawOrder)),
    );
  }
}

class OrderBatchResult {
  const OrderBatchResult({
    required this.requested,
    required this.completed,
    required this.failed,
    required this.results,
  });

  final int requested;
  final int completed;
  final int failed;
  final List<OrderBatchItem> results;

  /// Cancellation progress must not accept defaulted fields from an incomplete receipt.
  factory OrderBatchResult.fromCancellationJson(Map<String, dynamic> json) {
    final rows = json['results'];
    if (json['requested'] is! int ||
        json['completed'] is! int ||
        json['failed'] is! int ||
        rows is! List ||
        rows.isEmpty ||
        rows.length > 50) {
      throw const FormatException('批量撤单回执不完整');
    }
    for (final value in rows) {
      final item = asMap(value);
      if (item['index'] is! int ||
          item['success'] is! bool ||
          item['message'] is! String) {
        throw const FormatException('批量撤单回执字段无效');
      }
    }
    return OrderBatchResult.fromJson(json);
  }

  factory OrderBatchResult.fromJson(Map<String, dynamic> json) {
    return OrderBatchResult(
      requested: asInt(json['requested']),
      completed: asInt(json['completed']),
      failed: asInt(json['failed']),
      results: asList(
        json['results'],
      ).map((item) => OrderBatchItem.fromJson(asMap(item))).toList(),
    );
  }
}

class AlgoOrderModel {
  const AlgoOrderModel({
    required this.algoOrderId,
    required this.userId,
    required this.instrumentId,
    required this.product,
    required this.symbol,
    required this.algoType,
    required this.side,
    required this.priceTicks,
    required this.quantitySteps,
    required this.childQuantitySteps,
    required this.intervalSeconds,
    required this.durationSeconds,
    required this.marginMode,
    required this.positionSide,
    required this.reduceOnly,
    required this.postOnly,
    required this.timeInForce,
    required this.status,
    required this.executedQuantitySteps,
    required this.activeQuantitySteps,
    required this.childOrderCount,
    this.clientAlgoOrderId,
    this.currentOrderId,
    this.rejectReason,
  });

  final int algoOrderId;
  final int userId;
  final String instrumentId;
  final ProductMode product;
  final String? clientAlgoOrderId;
  final String symbol;
  final String algoType;
  final String side;
  final int priceTicks;
  final int quantitySteps;
  final int childQuantitySteps;
  final int intervalSeconds;
  final int durationSeconds;
  final String marginMode;
  final String positionSide;
  final bool reduceOnly;
  final bool postOnly;
  final String timeInForce;
  final String status;
  final int executedQuantitySteps;
  final int activeQuantitySteps;
  final int childOrderCount;
  final int? currentOrderId;
  final String? rejectReason;

  bool get isOpen =>
      const ['PENDING', 'RUNNING', 'CANCEL_REQUESTED'].contains(status);

  factory AlgoOrderModel.fromJson(
    Map<String, dynamic> json, {
    required ProductMode product,
  }) {
    int integer(String key, {int minimum = 0}) {
      final raw = json[key];
      final text = '$raw';
      final value =
          (raw is int || raw is String) && RegExp(r'^\d+$').hasMatch(text)
          ? BigInt.tryParse(text)
          : null;
      if (value == null ||
          value < BigInt.from(minimum) ||
          value > BigInt.from(9223372036854775807)) {
        throw FormatException('算法单 $key 无效');
      }
      return value.toInt();
    }

    final instrumentId = asString(json['instrumentId']);
    final quantity = integer('quantitySteps', minimum: 1);
    final child = integer('childQuantitySteps', minimum: 1);
    final executed = integer('executedQuantitySteps');
    final active = integer('activeQuantitySteps');
    final type = json['algoType'];
    final status = json['status'];
    final price = integer('priceTicks');
    final interval = integer(
      'intervalSeconds',
      minimum: type == 'ICEBERG' ? 0 : 1,
    );
    final duration = integer('durationSeconds', minimum: 1);
    if (!RegExp(r'^[1-9]\d*$').hasMatch(instrumentId) ||
        asString(json['clientAlgoOrderId']).trim().isEmpty ||
        asString(json['clientAlgoOrderId']).length > 64 ||
        (json.containsKey('productLine') &&
            json['productLine'] != product.productLine) ||
        !const ['TWAP', 'ICEBERG'].contains(type) ||
        !const ['BUY', 'SELL'].contains(json['side']) ||
        !const ['CROSS', 'ISOLATED'].contains(json['marginMode']) ||
        !const ['NET', 'LONG', 'SHORT'].contains(json['positionSide']) ||
        !const ['GTC', 'GTX', 'IOC'].contains(json['timeInForce']) ||
        !const [
          'PENDING',
          'RUNNING',
          'CANCEL_REQUESTED',
          'CANCELED',
          'COMPLETED',
          'FAILED',
        ].contains(status) ||
        json['reduceOnly'] is! bool ||
        json['postOnly'] is! bool ||
        child > quantity ||
        BigInt.from(executed) + BigInt.from(active) > BigInt.from(quantity) ||
        (type == 'ICEBERG' && (price == 0 || interval != 0)) ||
        (type == 'TWAP' && duration < interval) ||
        (product.isSpot &&
            (json['positionSide'] != 'NET' || json['reduceOnly'] != false))) {
      throw const FormatException('算法单身份或进度无效');
    }
    return AlgoOrderModel(
      algoOrderId: integer('algoOrderId', minimum: 1),
      userId: integer('userId', minimum: 1),
      instrumentId: instrumentId,
      product: product,
      clientAlgoOrderId: nullableString(json['clientAlgoOrderId']),
      symbol: asString(json['symbol']),
      algoType: asString(json['algoType'], fallback: 'TWAP'),
      side: asString(json['side'], fallback: 'BUY'),
      priceTicks: price,
      quantitySteps: quantity,
      childQuantitySteps: child,
      intervalSeconds: interval,
      durationSeconds: duration,
      marginMode: asString(json['marginMode'], fallback: 'CROSS'),
      positionSide: asString(json['positionSide'], fallback: 'NET'),
      reduceOnly: asBool(json['reduceOnly']),
      postOnly: asBool(json['postOnly']),
      timeInForce: asString(json['timeInForce'], fallback: 'GTC'),
      status: asString(json['status'], fallback: 'PENDING'),
      executedQuantitySteps: executed,
      activeQuantitySteps: active,
      childOrderCount: integer('childOrderCount'),
      currentOrderId: json['currentOrderId'] == null
          ? null
          : integer('currentOrderId', minimum: 1),
      rejectReason: nullableString(json['rejectReason']),
    );
  }
}

class AlgoOrderBatchItem {
  const AlgoOrderBatchItem({
    required this.index,
    required this.success,
    required this.message,
    this.order,
  });

  final int index;
  final bool success;
  final String message;
  final AlgoOrderModel? order;

  factory AlgoOrderBatchItem.fromJson(
    Map<String, dynamic> json, {
    required ProductMode product,
  }) {
    final rawOrder = json['algoOrder'];
    return AlgoOrderBatchItem(
      index: asInt(json['index']),
      success: asBool(json['success']),
      message: asString(json['message']),
      order: rawOrder == null
          ? null
          : AlgoOrderModel.fromJson(asMap(rawOrder), product: product),
    );
  }
}

class AlgoOrderBatchResult {
  const AlgoOrderBatchResult({
    required this.requested,
    required this.completed,
    required this.failed,
    required this.results,
  });

  final int requested;
  final int completed;
  final int failed;
  final List<AlgoOrderBatchItem> results;

  factory AlgoOrderBatchResult.fromJson(
    Map<String, dynamic> json, {
    required ProductMode product,
  }) {
    return AlgoOrderBatchResult(
      requested: asInt(json['requested']),
      completed: asInt(json['completed']),
      failed: asInt(json['failed']),
      results: asList(json['results'])
          .map(
            (item) =>
                AlgoOrderBatchItem.fromJson(asMap(item), product: product),
          )
          .toList(),
    );
  }
}

class AlgoOrderDraft {
  const AlgoOrderDraft({
    required this.algoType,
    required this.side,
    required this.priceTicks,
    required this.quantitySteps,
    required this.childQuantitySteps,
    required this.intervalSeconds,
    required this.durationSeconds,
    required this.marginMode,
    required this.positionSide,
    required this.reduceOnly,
    required this.postOnly,
  });

  final String algoType;
  final String side;
  final int priceTicks;
  final int quantitySteps;
  final int childQuantitySteps;
  final int intervalSeconds;
  final int durationSeconds;
  final String marginMode;
  final String positionSide;
  final bool reduceOnly;
  final bool postOnly;
}

class CancelAllAfterResult {
  const CancelAllAfterResult({
    required this.userId,
    required this.active,
    required this.updatedAt,
    this.instrumentId,
    this.triggerAt,
  });

  final int userId;
  final String? instrumentId;
  final bool active;
  final DateTime? triggerAt;
  final DateTime updatedAt;

  factory CancelAllAfterResult.fromJson(Map<String, dynamic> json) {
    return CancelAllAfterResult(
      userId: requireInt64(json['userId'], 'userId'),
      instrumentId: nullableString(json['instrumentId']),
      active: asBool(json['active']),
      triggerAt: DateTime.tryParse(asString(json['triggerAt'])),
      updatedAt:
          DateTime.tryParse(asString(json['updatedAt'])) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

class AmendOrderResult {
  const AmendOrderResult({
    required this.originalOrder,
    required this.replacementOrder,
    required this.cancelRequested,
    required this.message,
  });

  final OrderModel originalOrder;
  final OrderModel replacementOrder;
  final bool cancelRequested;
  final String message;

  factory AmendOrderResult.fromJson(Map<String, dynamic> json) {
    return AmendOrderResult(
      originalOrder: OrderModel.fromJson(asMap(json['originalOrder'])),
      replacementOrder: OrderModel.fromJson(asMap(json['replacementOrder'])),
      cancelRequested: asBool(json['cancelRequested']),
      message: asString(json['message']),
    );
  }
}

class AmendOrderBatchItem {
  const AmendOrderBatchItem({
    required this.index,
    required this.success,
    required this.message,
    this.amend,
  });

  final int index;
  final bool success;
  final String message;
  final AmendOrderResult? amend;

  factory AmendOrderBatchItem.fromJson(Map<String, dynamic> json) {
    final rawAmend = json['amend'];
    return AmendOrderBatchItem(
      index: asInt(json['index']),
      success: asBool(json['success']),
      message: asString(json['message']),
      amend: rawAmend == null
          ? null
          : AmendOrderResult.fromJson(asMap(rawAmend)),
    );
  }
}

class AmendOrderBatchResult {
  const AmendOrderBatchResult({
    required this.requested,
    required this.completed,
    required this.failed,
    required this.results,
  });

  final int requested;
  final int completed;
  final int failed;
  final List<AmendOrderBatchItem> results;

  factory AmendOrderBatchResult.fromJson(Map<String, dynamic> json) {
    return AmendOrderBatchResult(
      requested: asInt(json['requested']),
      completed: asInt(json['completed']),
      failed: asInt(json['failed']),
      results: asList(
        json['results'],
      ).map((item) => AmendOrderBatchItem.fromJson(asMap(item))).toList(),
    );
  }
}

class TriggerOrderModel {
  const TriggerOrderModel({
    required this.triggerOrderId,
    required this.symbol,
    required this.side,
    required this.triggerType,
    required this.triggerCondition,
    required this.triggerPriceTicks,
    this.activationPriceTicks,
    this.callbackRatePpm,
    this.highestPriceTicks,
    this.lowestPriceTicks,
    this.activatedAt,
    required this.orderType,
    required this.timeInForce,
    required this.priceTicks,
    required this.quantitySteps,
    required this.marginMode,
    required this.positionSide,
    required this.status,
    this.placedOrderId,
    this.instrumentId = '',
    this.clientTriggerOrderId = '',
    this.ocoGroupId,
    this.priceSource = 'MARK',
    this.userId = 0,
  });

  final int triggerOrderId;
  final String symbol;
  final String side;
  final String triggerType;
  final String triggerCondition;
  final int triggerPriceTicks;
  final int? activationPriceTicks;
  final int? callbackRatePpm;
  final int? highestPriceTicks;
  final int? lowestPriceTicks;
  final String? activatedAt;
  final String orderType;
  final String timeInForce;
  final int priceTicks;
  final int quantitySteps;
  final String marginMode;
  final String positionSide;
  final String status;
  final int? placedOrderId;
  final String instrumentId, clientTriggerOrderId, priceSource;
  final String? ocoGroupId;
  final int userId;

  factory TriggerOrderModel.fromJson(Map<String, dynamic> json) {
    final placedOrderId = json['placedOrderId'];
    return TriggerOrderModel(
      userId: requireInt64(json['userId'], 'userId'),
      triggerOrderId: requireInt64(json['triggerOrderId'], 'triggerOrderId'),
      instrumentId: asString(json['instrumentId']),
      clientTriggerOrderId: asString(json['clientTriggerOrderId']),
      ocoGroupId: nullableString(json['ocoGroupId']),
      priceSource: asString(json['priceSource'], fallback: 'MARK'),
      symbol: asString(json['symbol']),
      side: asString(json['side'], fallback: 'SELL'),
      triggerType: asString(json['triggerType'], fallback: 'TAKE_PROFIT'),
      triggerCondition: asString(json['triggerCondition']),
      triggerPriceTicks: requireInt64(
        json['triggerPriceTicks'],
        'triggerPriceTicks',
      ),
      activationPriceTicks: nullableInt64(
        json['activationPriceTicks'],
        'activationPriceTicks',
      ),
      callbackRatePpm: nullableInt64(
        json['callbackRatePpm'],
        'callbackRatePpm',
      ),
      highestPriceTicks: nullableInt64(
        json['highestPriceTicks'],
        'highestPriceTicks',
      ),
      lowestPriceTicks: nullableInt64(
        json['lowestPriceTicks'],
        'lowestPriceTicks',
      ),
      activatedAt: nullableString(json['activatedAt']),
      orderType: asString(json['orderType'], fallback: 'MARKET'),
      timeInForce: asString(json['timeInForce'], fallback: 'IOC'),
      priceTicks: requireInt64(json['priceTicks'], 'priceTicks'),
      quantitySteps: requireInt64(json['quantitySteps'], 'quantitySteps'),
      marginMode: asString(json['marginMode'], fallback: 'CROSS'),
      positionSide: asString(json['positionSide'], fallback: 'NET'),
      status: asString(json['status'], fallback: 'NEW'),
      placedOrderId: nullableInt64(placedOrderId, 'placedOrderId'),
    );
  }
}

class TriggerOrderBatchItem {
  const TriggerOrderBatchItem({
    required this.index,
    required this.success,
    required this.message,
    this.order,
  });

  final int index;
  final bool success;
  final String message;
  final TriggerOrderModel? order;

  factory TriggerOrderBatchItem.fromJson(Map<String, dynamic> json) {
    final rawOrder = json['order'];
    return TriggerOrderBatchItem(
      index: asInt(json['index']),
      success: asBool(json['success']),
      message: asString(json['message']),
      order: rawOrder == null
          ? null
          : TriggerOrderModel.fromJson(asMap(rawOrder)),
    );
  }
}

class TriggerOrderBatchResult {
  const TriggerOrderBatchResult({
    required this.requested,
    required this.completed,
    required this.failed,
    required this.results,
  });

  final int requested;
  final int completed;
  final int failed;
  final List<TriggerOrderBatchItem> results;

  factory TriggerOrderBatchResult.fromAtomicOcoJson(Map<String, dynamic> json) {
    final rows = json['results'];
    if (json['requested'] is! int ||
        json['completed'] is! int ||
        json['failed'] is! int ||
        rows is! List ||
        rows.length != 2) {
      throw const FormatException('OCO 回执字段不完整');
    }
    for (final value in rows) {
      final row = asMap(value);
      if (row['index'] is! int ||
          row['success'] is! bool ||
          row['order'] is! Map) {
        throw const FormatException('OCO 回执档位不完整');
      }
    }
    return TriggerOrderBatchResult.fromJson(json);
  }

  factory TriggerOrderBatchResult.fromJson(Map<String, dynamic> json) {
    return TriggerOrderBatchResult(
      requested: asInt(json['requested']),
      completed: asInt(json['completed']),
      failed: asInt(json['failed']),
      results: asList(
        json['results'],
      ).map((item) => TriggerOrderBatchItem.fromJson(asMap(item))).toList(),
    );
  }
}

class TriggerOrderDraft {
  const TriggerOrderDraft({
    required this.side,
    required this.triggerType,
    required this.triggerPriceTicks,
    this.activationPriceTicks,
    this.callbackRatePpm,
    required this.quantitySteps,
    required this.marginMode,
    required this.positionSide,
    this.priceSource = 'MARK',
    this.orderType = 'MARKET',
    this.priceTicks = 0,
  });

  final String side;
  final String triggerType;
  final int triggerPriceTicks;
  final int? activationPriceTicks;
  final int? callbackRatePpm;
  final int quantitySteps;
  final String marginMode;
  final String positionSide;
  final String priceSource, orderType;
  final int priceTicks;
}

class AccountRisk {
  const AccountRisk({
    required this.settleAsset,
    required this.equityUnits,
    required this.maintenanceMarginUnits,
    required this.marginRatioPpm,
    required this.status,
  });

  final String settleAsset;
  final int equityUnits;
  final int maintenanceMarginUnits;
  final int marginRatioPpm;
  final String status;

  factory AccountRisk.fromJson(Map<String, dynamic> json) {
    final maintenance = requireInt64(
      json['maintenanceMarginUnits'],
      'maintenanceMarginUnits',
    );
    final ratio = requireInt64(json['marginRatioPpm'], 'marginRatioPpm');
    if (maintenance < 0 ||
        ratio < 0 ||
        !const {'NORMAL', 'WARNING', 'LIQUIDATION'}.contains(json['status'])) {
      throw const FormatException('账户风险指标无效');
    }
    return AccountRisk(
      settleAsset: requireString(json['settleAsset'], 'settleAsset'),
      equityUnits: requireInt64(json['equityUnits'], 'equityUnits'),
      maintenanceMarginUnits: maintenance,
      marginRatioPpm: ratio,
      status: json['status'] as String,
    );
  }
}

class PositionRisk {
  const PositionRisk({
    required this.symbol,
    required this.positionSide,
    required this.markPriceTicks,
    required this.unrealizedPnlUnits,
    required this.positionMarginUnits,
    required this.marginRatioPpm,
    required this.status,
    this.maintenanceMarginUnits,
    this.liquidationPriceTicks,
  });

  final String symbol;
  final String positionSide;
  final int? markPriceTicks;
  final int? unrealizedPnlUnits;
  final int? positionMarginUnits;
  final int? marginRatioPpm;
  final String status;
  final int? maintenanceMarginUnits;
  final int? liquidationPriceTicks;

  factory PositionRisk.fromJson(Map<String, dynamic> json) {
    return PositionRisk(
      symbol: asString(json['symbol']),
      positionSide: asString(json['positionSide'], fallback: 'NET'),
      markPriceTicks: nullableInt64(json['markPriceTicks'], 'markPriceTicks'),
      unrealizedPnlUnits: nullableInt64(
        json['unrealizedPnlUnits'],
        'unrealizedPnlUnits',
      ),
      positionMarginUnits: nullableInt64(
        json['positionMarginUnits'],
        'positionMarginUnits',
      ),
      marginRatioPpm: nullableInt64(json['marginRatioPpm'], 'marginRatioPpm'),
      status: asString(json['status'], fallback: 'PENDING'),
      maintenanceMarginUnits: nullableInt64(
        json['maintenanceMarginUnits'],
        'maintenanceMarginUnits',
      ),
      liquidationPriceTicks: nullableInt64(
        json['liquidationPriceTicks'],
        'liquidationPriceTicks',
      ),
    );
  }
}

class LiquidationOrder {
  const LiquidationOrder({
    required this.orderId,
    required this.instrumentId,
    required this.status,
    required this.quantitySteps,
  });

  final int orderId;
  final String instrumentId;
  final String status;
  final int quantitySteps;

  factory LiquidationOrder.fromJson(Map<String, dynamic> json) {
    final orderId = requireInt64(
      json['liquidationOrderId'],
      'liquidationOrderId',
    );
    final instrumentId = requireInt64(json['instrumentId'], 'instrumentId');
    final quantity = requireInt64(json['quantitySteps'], 'quantitySteps');
    if (orderId <= 0 || instrumentId <= 0 || quantity <= 0) {
      throw const FormatException('强平历史的身份和数量必须为正数');
    }
    return LiquidationOrder(
      orderId: orderId,
      instrumentId: instrumentId.toString(),
      status: asString(json['status']),
      quantitySteps: quantity,
    );
  }
}

class WalletPortfolio {
  const WalletPortfolio({
    required this.generatedAt,
    required this.assets,
    required this.assetCount,
  });

  final String generatedAt;
  final List<WalletAssetSummary> assets;
  final int assetCount;

  double get totalBalance {
    return assets.fold<double>(0, (sum, asset) => sum + asset.totalBalance);
  }

  factory WalletPortfolio.empty() {
    return const WalletPortfolio(generatedAt: '', assets: [], assetCount: 0);
  }

  factory WalletPortfolio.fromJson(Map<String, dynamic> json) {
    final rawAssets = json['assets'];
    if (rawAssets is! List) throw const FormatException('钱包资产列表缺失或无效');
    final seen = <String>{};
    final assets = rawAssets.map((item) {
      if (item is! Map<String, dynamic>) throw const FormatException('钱包资产无效');
      final asset = WalletAssetSummary.fromJson(item);
      if (!seen.add(asset.symbol)) throw const FormatException('钱包资产重复');
      return asset;
    }).toList();
    return WalletPortfolio(
      generatedAt: asString(json['generatedAt']),
      assets: assets,
      assetCount: asInt(json['assetCount'], fallback: assets.length),
    );
  }
}

WalletPortfolio fallbackWalletPortfolio() {
  return const WalletPortfolio(
    generatedAt: 'demo',
    assetCount: 2,
    assets: [
      WalletAssetSummary(
        symbol: 'SPEX',
        availableBalance: 135.00000009,
        lockedBalance: 0,
        totalBalance: 135.00000009,
        chains: [
          WalletChainAsset(
            chain: 'Surprising Chain',
            symbol: 'SPEX',
            network: 'Surprising Chain',
            family: 'EVM',
            standard: 'Native',
            nativeAsset: true,
            nativeSymbol: 'SPEX',
            availableBalance: 135.00000009,
            lockedBalance: 0,
            totalBalance: 135.00000009,
            addresses: [],
          ),
        ],
      ),
      WalletAssetSummary(
        symbol: 'BTC',
        availableBalance: 0.0195464,
        lockedBalance: 0,
        totalBalance: 0.0195464,
        chains: [
          WalletChainAsset(
            chain: 'BTC',
            symbol: 'BTC',
            network: 'Bitcoin',
            family: 'BTC',
            standard: 'Native',
            nativeAsset: true,
            nativeSymbol: 'BTC',
            availableBalance: 0.0195464,
            lockedBalance: 0,
            totalBalance: 0.0195464,
            addresses: [],
          ),
        ],
      ),
    ],
  );
}

class WalletAssetSummary {
  const WalletAssetSummary({
    required this.symbol,
    required this.availableBalance,
    required this.lockedBalance,
    required this.totalBalance,
    required this.chains,
    this.availableBalanceText,
  });

  final String symbol;
  final double availableBalance;
  final double lockedBalance;
  final double totalBalance;
  final List<WalletChainAsset> chains;

  /// Exact decimal from the server; doubles are used only for approximate valuation.
  final String? availableBalanceText;
  String? get availableAmount => plainNonnegativeDecimal(
    availableBalanceText ?? availableBalance.toString(),
  );

  factory WalletAssetSummary.fromJson(Map<String, dynamic> json) {
    return WalletAssetSummary(
      symbol: requireString(json['symbol'], 'symbol'),
      availableBalance: requireFiniteDouble(
        json['availableBalance'],
        'availableBalance',
      ),
      availableBalanceText: asString(json['availableBalance']),
      lockedBalance: requireFiniteDouble(
        json['lockedBalance'],
        'lockedBalance',
      ),
      totalBalance: requireFiniteDouble(json['totalBalance'], 'totalBalance'),
      chains: asList(
        json['chains'],
      ).map((item) => WalletChainAsset.fromJson(asMap(item))).toList(),
    );
  }
}

class WalletChainAsset {
  const WalletChainAsset({
    required this.chain,
    required this.symbol,
    required this.network,
    required this.family,
    required this.standard,
    required this.nativeAsset,
    required this.nativeSymbol,
    required this.availableBalance,
    required this.lockedBalance,
    required this.totalBalance,
    required this.addresses,
  });

  final String chain;
  final String symbol;
  final String network;
  final String family;
  final String standard;
  final bool nativeAsset;
  final String nativeSymbol;
  final double availableBalance;
  final double lockedBalance;
  final double totalBalance;
  final List<WalletAddressRef> addresses;

  String get label => '$chain ${network.isEmpty ? '' : '· $network'}'.trim();

  factory WalletChainAsset.fromJson(Map<String, dynamic> json) {
    return WalletChainAsset(
      chain: asString(json['chain']),
      symbol: asString(json['symbol']),
      network: asString(json['network']),
      family: asString(json['family']),
      standard: asString(
        json['standard'] ?? json['tokenStandard'] ?? json['tokenstandard'],
      ),
      nativeAsset: asBool(json['nativeAsset'] ?? json['nativeasset']),
      nativeSymbol: asString(json['nativeSymbol'] ?? json['nativesymbol']),
      availableBalance: requireFiniteDouble(
        json['availableBalance'],
        'availableBalance',
      ),
      lockedBalance: requireFiniteDouble(
        json['lockedBalance'],
        'lockedBalance',
      ),
      totalBalance: requireFiniteDouble(json['totalBalance'], 'totalBalance'),
      addresses: asList(
        json['addresses'],
      ).map((item) => WalletAddressRef.fromJson(asMap(item))).toList(),
    );
  }
}

class WalletAddressRef {
  const WalletAddressRef({
    required this.chain,
    required this.symbol,
    required this.address,
    required this.ownerAddress,
    required this.addressIndex,
  });

  final String chain;
  final String symbol;
  final String address;
  final String ownerAddress;
  final int addressIndex;

  factory WalletAddressRef.fromJson(Map<String, dynamic> json) {
    return WalletAddressRef(
      chain: asString(json['chain']),
      symbol: asString(json['symbol']),
      address: asString(json['address']),
      ownerAddress: asString(json['ownerAddress']),
      addressIndex: asInt(json['addressIndex']),
    );
  }
}

class WalletDepositAddress {
  const WalletDepositAddress({
    required this.chain,
    required this.symbol,
    required this.network,
    required this.standard,
    required this.nativeAsset,
    required this.nativeSymbol,
    required this.address,
    required this.qrCodeDataUrl,
    required this.ownerAddress,
    required this.accountId,
    required this.addressIndex,
    required this.memo,
    required this.warnings,
  });

  final String chain;
  final String symbol;
  final String network;
  final String standard;
  final bool nativeAsset;
  final String nativeSymbol;
  final String address;
  final String qrCodeDataUrl;
  final String ownerAddress;
  final String accountId;
  final int addressIndex;
  final String memo;
  final List<String> warnings;

  factory WalletDepositAddress.fromJson(Map<String, dynamic> json) {
    return WalletDepositAddress(
      chain: asString(json['chain']),
      symbol: asString(json['symbol']),
      network: asString(json['network']),
      standard: asString(json['standard']),
      nativeAsset: asBool(json['nativeAsset']),
      nativeSymbol: asString(json['nativeSymbol']),
      address: asString(json['address']),
      qrCodeDataUrl: asString(json['qrCodeDataUrl']),
      ownerAddress: asString(json['ownerAddress']),
      accountId: asString(json['accountId']),
      addressIndex: asInt(json['addressIndex']),
      memo: asString(json['memo']),
      warnings: asList(json['warnings']).map((item) => '$item').toList(),
    );
  }
}

class WalletOrderRecord {
  const WalletOrderRecord({
    required this.type,
    required this.refNo,
    required this.chain,
    required this.symbol,
    required this.amount,
    required this.status,
    required this.toAddress,
    required this.txHash,
    required this.errorMessage,
    required this.updatedAt,
    this.platformFee,
    this.receivedAmount,
    this.networkFee,
    this.networkFeeAsset,
  });
  final String type,
      refNo,
      chain,
      symbol,
      amount,
      status,
      toAddress,
      txHash,
      errorMessage,
      updatedAt;
  final String? platformFee, receivedAmount, networkFee, networkFeeAsset;
  factory WalletOrderRecord.fromJson(Map<String, dynamic> json) {
    String? decimal(String field, {bool required = false}) {
      final value = json[field];
      if (value == null && !required) return null;
      if (value is! String ||
          value.length > 120 ||
          plainNonnegativeDecimal(value) == null) {
        throw FormatException('资金记录金额格式无效：$field');
      }
      return plainNonnegativeDecimal(value);
    }

    return WalletOrderRecord(
      type: asString(json['type']),
      refNo: asString(json['refNo']),
      chain: asString(json['chain']),
      symbol: asString(json['assetSymbol'] ?? json['asset']),
      amount: decimal('amount', required: true)!,
      platformFee: decimal('platformFee'),
      receivedAmount: decimal('receivedAmount'),
      networkFee: decimal('networkFee'),
      networkFeeAsset: nullableString(json['networkFeeAsset']),
      status: asString(json['status']),
      toAddress: asString(json['toAddress']),
      txHash: asString(json['txHash']),
      errorMessage: asString(json['errorMessage']),
      updatedAt: asString(json['updatedAt']),
    );
  }
}

double unitsToDecimal(int units) => units / 100000000.0;

int decimalToUnits(double value) => (value * 100000000.0).round();

String money(double value, {int digits = 2}) {
  if (!value.isFinite) return '--';
  return value.toStringAsFixed(digits);
}

String compactInt(int value) {
  final absValue = value.abs();
  if (absValue >= 1000000000) return '${(value / 1000000000).toStringAsFixed(2)}B';
  if (absValue >= 1000000) return '${(value / 1000000).toStringAsFixed(2)}M';
  if (absValue >= 1000) return '${(value / 1000).toStringAsFixed(2)}K';
  return '$value';
}

String compactMoney(double value, {int digits = 2}) {
  if (!value.isFinite) return '--';
  final absValue = value.abs();
  if (absValue >= 1e9) return '${(value / 1e9).toStringAsFixed(2)}B';
  if (absValue >= 1e6) return '${(value / 1e6).toStringAsFixed(2)}M';
  return value.toStringAsFixed(digits);
}

String percentageFromPpm(int ppm) => '${(ppm / 10000.0).toStringAsFixed(2)}%';

Map<String, dynamic> asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, val) => MapEntry('$key', val));
  return <String, dynamic>{};
}

List<dynamic> asList(Object? value) => value is List ? value : const [];

String asString(Object? value, {String fallback = ''}) {
  if (value == null) return fallback;
  final string = value.toString();
  return string.isEmpty ? fallback : string;
}

String? nullableString(Object? value) {
  if (value == null) return null;
  final string = value.toString();
  return string.isEmpty ? null : string;
}

DateTime? asNullableDateTime(Object? value) {
  final string = nullableString(value);
  if (string == null) return null;
  return DateTime.tryParse(string);
}

final _int64Min = BigInt.parse('-9223372036854775808');
final _int64Max = BigInt.parse('9223372036854775807');
final _integerText = RegExp(r'^-?(?:0|[1-9]\d*)$');

/// Financial integers never pass through floating point, rounding or saturation.
int? parseInt64(Object? value) {
  if (value is int) return value;
  if (value is! String || value.length > 20 || !_integerText.hasMatch(value)) {
    return null;
  }
  final integer = BigInt.tryParse(value);
  if (integer == null || integer < _int64Min || integer > _int64Max) {
    return null;
  }
  return integer.toInt();
}

int requireInt64(Object? value, String field) =>
    parseInt64(value) ?? (throw FormatException('$field 必须为有效的 int64 整数'));

int? nullableInt64(Object? value, String field) =>
    value == null ? null : requireInt64(value, field);

String requireString(Object? value, String field) {
  if (value is! String || value.isEmpty || value.trim() != value) {
    throw FormatException('$field 缺失或无效');
  }
  return value;
}

double requireFiniteDouble(Object? value, String field) {
  final parsed = value is num
      ? value.toDouble()
      : value is String
      ? double.tryParse(value)
      : null;
  if (parsed == null || !parsed.isFinite) throw FormatException('$field 缺失或无效');
  return parsed;
}

int asInt(Object? value, {int fallback = 0}) =>
    value == null ? fallback : requireInt64(value, 'integer');

int? asNullableInt(Object? value) => nullableInt64(value, 'integer');

double asDouble(Object? value, {double fallback = 0}) =>
    value == null ? fallback : requireFiniteDouble(value, 'number');

bool asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = value?.toString().toLowerCase();
  return text == 'true' || text == '1' || text == 'yes';
}

List<Instrument> fallbackInstruments() {
  return const [
    Instrument(
      symbol: 'BTC-USDT',
      instrumentType: 'PERPETUAL',
      quoteScaleUnits: 100000000,
      contractType: 'LINEAR_PERPETUAL',
      baseAsset: 'BTC',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 10000000,
      quantityStepUnits: 100000,
      pricePrecision: 1,
      quantityPrecision: 0,
      maxLeveragePpm: 100000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'ETH-USDT',
      instrumentType: 'PERPETUAL',
      quoteScaleUnits: 100000000,
      contractType: 'LINEAR_PERPETUAL',
      baseAsset: 'ETH',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 1000000,
      quantityStepUnits: 1,
      pricePrecision: 2,
      quantityPrecision: 0,
      maxLeveragePpm: 100000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'BTC-USDC',
      instrumentType: 'PERPETUAL',
      quoteScaleUnits: 100000000,
      contractType: 'LINEAR_PERPETUAL',
      baseAsset: 'BTC',
      quoteAsset: 'USDC',
      settleAsset: 'USDC',
      priceTickUnits: 10000000,
      quantityStepUnits: 100000,
      pricePrecision: 1,
      quantityPrecision: 0,
      maxLeveragePpm: 100000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'SOL-USDT',
      instrumentType: 'PERPETUAL',
      quoteScaleUnits: 100000000,
      contractType: 'LINEAR_PERPETUAL',
      baseAsset: 'SOL',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 1000000,
      quantityStepUnits: 1,
      pricePrecision: 2,
      quantityPrecision: 0,
      maxLeveragePpm: 50000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'ETH-USDC',
      instrumentType: 'PERPETUAL',
      quoteScaleUnits: 100000000,
      contractType: 'LINEAR_PERPETUAL',
      baseAsset: 'ETH',
      quoteAsset: 'USDC',
      settleAsset: 'USDC',
      priceTickUnits: 1000000,
      quantityStepUnits: 1,
      pricePrecision: 2,
      quantityPrecision: 0,
      maxLeveragePpm: 100000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'XAUT-USDT',
      instrumentType: 'PERPETUAL',
      quoteScaleUnits: 100000000,
      contractType: 'LINEAR_PERPETUAL',
      baseAsset: 'XAUT',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 1000000,
      quantityStepUnits: 1,
      pricePrecision: 2,
      quantityPrecision: 0,
      maxLeveragePpm: 20000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'BTC-USDT-SPOT',
      instrumentType: 'SPOT',
      baseScaleUnits: 100000000,
      quoteScaleUnits: 100000000,
      contractType: 'SPOT',
      baseAsset: 'BTC',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 10000000,
      quantityStepUnits: 100000,
      pricePrecision: 1,
      quantityPrecision: 0,
      maxLeveragePpm: 1000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'ETH-USDT-SPOT',
      instrumentType: 'SPOT',
      baseScaleUnits: 100000000,
      quoteScaleUnits: 100000000,
      contractType: 'SPOT',
      baseAsset: 'ETH',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 1000000,
      quantityStepUnits: 1,
      pricePrecision: 2,
      quantityPrecision: 0,
      maxLeveragePpm: 1000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'SOL-USDT-SPOT',
      instrumentType: 'SPOT',
      baseScaleUnits: 100000000,
      quoteScaleUnits: 100000000,
      contractType: 'SPOT',
      baseAsset: 'SOL',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 1000000,
      quantityStepUnits: 1,
      pricePrecision: 2,
      quantityPrecision: 0,
      maxLeveragePpm: 1000000,
      status: 'TRADING',
    ),
    Instrument(
      symbol: 'BTC-USDT-260925',
      instrumentType: 'DELIVERY',
      quoteScaleUnits: 100000000,
      contractType: 'LINEAR_DELIVERY',
      baseAsset: 'BTC',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 10000000,
      quantityStepUnits: 100000,
      pricePrecision: 1,
      quantityPrecision: 0,
      maxLeveragePpm: 50000000,
      status: 'TRADING',
      underlyingSymbol: 'BTC-USDT',
      settlementMethod: 'CASH',
    ),
    Instrument(
      symbol: 'BTC-USD-260925',
      instrumentType: 'DELIVERY',
      quoteScaleUnits: 100000000,
      contractType: 'INVERSE_DELIVERY',
      baseAsset: 'BTC',
      quoteAsset: 'USD',
      settleAsset: 'BTC',
      priceTickUnits: 10000000,
      quantityStepUnits: 100000,
      pricePrecision: 1,
      quantityPrecision: 0,
      maxLeveragePpm: 50000000,
      status: 'TRADING',
      underlyingSymbol: 'BTC-USD',
      settlementMethod: 'CASH',
    ),
    Instrument(
      symbol: 'BTC-USDT-260925-70000-C',
      instrumentType: 'OPTION',
      quoteScaleUnits: 100000000,
      contractType: 'VANILLA_OPTION',
      baseAsset: 'BTC',
      quoteAsset: 'USDT',
      settleAsset: 'USDT',
      priceTickUnits: 1000000,
      quantityStepUnits: 100000,
      pricePrecision: 2,
      quantityPrecision: 0,
      maxLeveragePpm: 1000000,
      status: 'TRADING',
      underlyingSymbol: 'BTC-USDT',
      strikePriceUnits: 7000000000000,
      optionType: 'CALL',
      optionExerciseStyle: 'EUROPEAN',
      settlementMethod: 'CASH',
    ),
  ];
}

List<Candle> fallbackCandles() {
  final now = DateTime.now().subtract(const Duration(minutes: 80));
  var price = 65000.0;
  return List.generate(80, (index) {
    final swing = math.sin(index / 5.0) * 180 + math.cos(index / 3.0) * 80;
    final open = price;
    final close = price + swing / 12;
    final high = math.max(open, close) + 90 + index % 7;
    final low = math.min(open, close) - 80 - index % 5;
    price = close;
    return Candle(
      openTime: now.add(Duration(minutes: index)),
      open: open,
      high: high,
      low: low,
      close: close,
      volume: 80 + index * 3.0,
    );
  });
}

/// REST history and live events overlap after reconnect; retain one row per trade.
List<Map<String, dynamic>> mergeRecentTrades(
  List<Map<String, dynamic>> older,
  List<Map<String, dynamic>> newer,
) {
  final rows = <String, Map<String, dynamic>>{};
  for (final row in [...older, ...newer]) {
    final id = asString(row['tradeId'], fallback: asString(row['sequence']));
    if (id.isEmpty) continue;
    rows[id] = {...?rows[id], ...row};
  }
  final result = rows.values.toList()
    ..sort((a, b) {
      final left = asString(a['tradeId']).split(':');
      final right = asString(b['tradeId']).split(':');
      if (left.length == 5 && right.length == 5 && left.first == right.first) {
        for (var i = 1; i < 5; i++) {
          final l = BigInt.tryParse(left[i]), r = BigInt.tryParse(right[i]);
          if (l == null || r == null) break;
          final order = r.compareTo(l);
          if (order != 0) return order;
        }
      }
      final sequence = a['sequence'] != null && b['sequence'] != null
          ? asInt(b['sequence']).compareTo(asInt(a['sequence']))
          : 0;
      if (sequence != 0) return sequence;
      final time = asString(b['eventTime']).compareTo(asString(a['eventTime']));
      if (time != 0) return time;
      final aId = BigInt.tryParse(asString(a['tradeId'])),
          bId = BigInt.tryParse(asString(b['tradeId']));
      return aId != null && bId != null ? bId.compareTo(aId) : 0;
    });
  return result.take(50).toList();
}

/// Convert a user decimal to integer increments without rounding an invalid tick.
int? decimalIncrement(
  String text,
  int incrementUnits, {
  int scaleUnits = 100000000,
}) {
  if (incrementUnits <= 0 ||
      scaleUnits <= 0 ||
      !RegExp(r'^10*$').hasMatch('$scaleUnits') ||
      !RegExp(r'^(?:\d+(?:\.\d*)?|\.\d+)$').hasMatch(text.trim())) {
    return null;
  }
  final parts = text.trim().split('.');
  final fraction = parts.length == 1 ? '' : parts.last;
  final numerator =
      BigInt.parse('${parts.first.isEmpty ? '0' : parts.first}$fraction') *
      BigInt.from(scaleUnits);
  final divisor =
      BigInt.from(10).pow(fraction.length) * BigInt.from(incrementUnits);
  if (numerator % divisor != BigInt.zero) return null;
  final value = numerator ~/ divisor;
  if (value > BigInt.from(9223372036854775807)) return null;
  return value.toInt();
}

DateTime? orderTimestamp(Object? raw) {
  if (raw == null) return null;
  final millis = int.tryParse('$raw');
  if (millis != null) {
    if (millis <= 0 || millis.abs() > 8640000000000000) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }
  return DateTime.tryParse('$raw');
}

String scaledAmount(BigInt? units, Object? scale) {
  final text = scale?.toString();
  if (units == null || text == null || !RegExp(r'^10*$').hasMatch(text)) {
    return '--';
  }
  final divisor = BigInt.parse(text);
  final fraction = units.abs().remainder(divisor);
  final digits = text.length - 1;
  final tail = fraction
      .toString()
      .padLeft(digits, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '${units.isNegative ? '-' : ''}${units.abs() ~/ divisor}${tail.isEmpty ? '' : '.$tail'}';
}

List<OrderBookLevel> aggregateBookLevels(
  List<OrderBookLevel> levels,
  int multiple, {
  required bool bids,
}) {
  if (multiple <= 0) throw ArgumentError.value(multiple, 'multiple');
  final buckets = <int, OrderBookLevel>{};
  for (final level in levels) {
    final bucket =
        (bids
            ? level.priceTicks ~/ multiple
            : (level.priceTicks + multiple - 1) ~/ multiple) *
        multiple;
    final previous = buckets[bucket];
    buckets[bucket] = OrderBookLevel(
      priceTicks: bucket,
      quantitySteps: (previous?.quantitySteps ?? 0) + level.quantitySteps,
      orderCount: (previous?.orderCount ?? 0) + level.orderCount,
    );
  }
  return buckets.values.toList()..sort(
    (a, b) => bids
        ? b.priceTicks.compareTo(a.priceTicks)
        : a.priceTicks.compareTo(b.priceTicks),
  );
}

/// Option premium is paid in full in settlement asset units; leverage does not divide it.
({String premium, String fee, String cash})? optionPremiumTerms({
  required Instrument instrument,
  required String side,
  required int? priceTicks,
  required String quantity,
  required int? takerFeeRatePpm,
}) {
  final contracts = decimalIncrement(quantity, 1, scaleUnits: 1);
  final multiplier = instrument.notionalMultiplierUnits;
  if (!instrument.isOption ||
      priceTicks == null ||
      priceTicks <= 0 ||
      contracts == null ||
      contracts <= 0 ||
      multiplier == null ||
      multiplier <= 0 ||
      instrument.settleScaleUnits == null ||
      takerFeeRatePpm == null ||
      takerFeeRatePpm.abs() > 1000000 ||
      !['BUY', 'SELL'].contains(side)) {
    return null;
  }
  final premium =
      BigInt.from(priceTicks) *
      BigInt.from(contracts) *
      BigInt.from(multiplier);
  if (premium > BigInt.from(9223372036854775807)) return null;
  final fee =
      ((premium * BigInt.from(takerFeeRatePpm.abs()) + BigInt.from(999999)) ~/
          BigInt.from(1000000)) *
      BigInt.from(takerFeeRatePpm < 0 ? -1 : 1);
  final scale = instrument.settleScaleUnits;
  final cash = side == 'BUY' ? premium + fee : premium - fee;
  final result = (
    premium: scaledAmount(premium, scale),
    fee: scaledAmount(fee, scale),
    cash: scaledAmount(cash, scale),
  );
  return result.cash == '--' ? null : result;
}

String triggerPriceSourceLabel(String source) => switch (source) {
  'MARK' => '标记价格',
  'LAST' => '最新成交价',
  'INDEX' => '指数价格',
  _ => '--',
};

// BigDecimal JSON strings may use an exponent. Normalize metadata with integer
// string operations, keeping tiny fees exact and bounding malformed exponents.
String? plainNonnegativeDecimal(String raw) {
  if (raw.length > 256) return null;
  final match = RegExp(
    r'^\+?(\d+)(?:\.(\d+))?(?:[eE]([+-]?\d+))?$',
  ).firstMatch(raw.trim());
  if (match == null) return null;
  final exponent = int.tryParse(match.group(3) ?? '0');
  if (exponent == null || exponent.abs() > 36) return null;
  final integer = match.group(1)!;
  var digits = integer + (match.group(2) ?? '');
  var point = integer.length + exponent;
  if (point <= 0) {
    digits = '${'0' * (1 - point)}$digits';
    point = 1;
  }
  if (point >= digits.length) digits += '0' * (point - digits.length + 1);
  final whole = digits
      .substring(0, point)
      .replaceFirst(RegExp(r'^0+(?=\d)'), '');
  final fraction = digits.substring(point).replaceFirst(RegExp(r'0+$'), '');
  return fraction.isEmpty ? whole : '$whole.$fraction';
}


class NotificationItem {
  const NotificationItem({
    required this.notificationId,
    required this.category,
    required this.title,
    required this.body,
    required this.createdAt,
    this.readAt,
    this.route,
    this.routeParams,
  });

  final int notificationId;
  final String category;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;
  final String? route;
  final String? routeParams;

  bool get isRead => readAt != null;

  NotificationItem copyWith({
    int? notificationId,
    String? category,
    String? title,
    String? body,
    DateTime? createdAt,
    DateTime? readAt,
    String? route,
    String? routeParams,
  }) {
    return NotificationItem(
      notificationId: notificationId ?? this.notificationId,
      category: category ?? this.category,
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      readAt: readAt ?? this.readAt,
      route: route ?? this.route,
      routeParams: routeParams ?? this.routeParams,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'notificationId': notificationId,
      'category': category,
      'title': title,
      'body': body,
      'createdAt': createdAt.toIso8601String(),
      'readAt': readAt?.toIso8601String(),
      'route': route,
      'routeParams': routeParams,
    };
  }

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      notificationId: (json['notificationId'] as num?)?.toInt() ?? 0,
      category: json['category'] as String? ?? 'SYSTEM',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      readAt: json['readAt'] != null
          ? DateTime.tryParse(json['readAt'].toString())
          : null,
      route: json['route'] as String?,
      routeParams: json['routeParams'] as String?,
    );
  }
}

class NotificationPreferences {
  const NotificationPreferences({
    required this.marketVolatilityPush,
    required this.marketVolatilityInApp,
    required this.marketVolatilityThresholdPct,
    required this.securityLoginPush,
    required this.securityLoginEmail,
    required this.tradingFillPush,
    required this.tradingFillInApp,
    required this.liquidationRiskPush,
    required this.liquidationRiskInApp,
    required this.assetTransferPush,
    required this.assetTransferInApp,
    required this.c2cOrderPush,
    required this.c2cOrderInApp,
    this.telegramEnabled = false,
    this.telegramSecurityAlert = true,
    this.telegramAssetTransfer = true,
    this.telegramLiquidationRisk = true,
    this.telegramTradingFill = false,
    this.telegramC2cOrder = true,
    this.telegramMarketVolatility = false,
    this.telegramKycStatus = true,
  });

  final bool marketVolatilityPush;
  final bool marketVolatilityInApp;
  final double marketVolatilityThresholdPct;
  final bool securityLoginPush;
  final bool securityLoginEmail;
  final bool tradingFillPush;
  final bool tradingFillInApp;
  final bool liquidationRiskPush;
  final bool liquidationRiskInApp;
  final bool assetTransferPush;
  final bool assetTransferInApp;
  final bool c2cOrderPush;
  final bool c2cOrderInApp;
  final bool telegramEnabled;
  final bool telegramSecurityAlert;
  final bool telegramAssetTransfer;
  final bool telegramLiquidationRisk;
  final bool telegramTradingFill;
  final bool telegramC2cOrder;
  final bool telegramMarketVolatility;
  final bool telegramKycStatus;

  factory NotificationPreferences.defaults() {
    return const NotificationPreferences(
      marketVolatilityPush: true,
      marketVolatilityInApp: true,
      marketVolatilityThresholdPct: 5.0,
      securityLoginPush: true,
      securityLoginEmail: true,
      tradingFillPush: true,
      tradingFillInApp: true,
      liquidationRiskPush: true,
      liquidationRiskInApp: true,
      assetTransferPush: true,
      assetTransferInApp: true,
      c2cOrderPush: true,
      c2cOrderInApp: true,
      telegramEnabled: false,
      telegramSecurityAlert: true,
      telegramAssetTransfer: true,
      telegramLiquidationRisk: true,
      telegramTradingFill: false,
      telegramC2cOrder: true,
      telegramMarketVolatility: false,
      telegramKycStatus: true,
    );
  }

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences(
      marketVolatilityPush: json['marketVolatilityPush'] == true,
      marketVolatilityInApp: json['marketVolatilityInApp'] != false,
      marketVolatilityThresholdPct: (json['marketVolatilityThresholdPct'] as num?)?.toDouble() ?? 5.0,
      securityLoginPush: json['securityLoginPush'] != false,
      securityLoginEmail: json['securityLoginEmail'] != false,
      tradingFillPush: json['tradingFillPush'] != false,
      tradingFillInApp: json['tradingFillInApp'] != false,
      liquidationRiskPush: json['liquidationRiskPush'] != false,
      liquidationRiskInApp: json['liquidationRiskInApp'] != false,
      assetTransferPush: json['assetTransferPush'] != false,
      assetTransferInApp: json['assetTransferInApp'] != false,
      c2cOrderPush: json['c2cOrderPush'] != false,
      c2cOrderInApp: json['c2cOrderInApp'] != false,
      telegramEnabled: json['telegramEnabled'] == true,
      telegramSecurityAlert: json['telegramSecurityAlert'] != false,
      telegramAssetTransfer: json['telegramAssetTransfer'] != false,
      telegramLiquidationRisk: json['telegramLiquidationRisk'] != false,
      telegramTradingFill: json['telegramTradingFill'] == true,
      telegramC2cOrder: json['telegramC2cOrder'] != false,
      telegramMarketVolatility: json['telegramMarketVolatility'] == true,
      telegramKycStatus: json['telegramKycStatus'] != false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'marketVolatilityPush': marketVolatilityPush,
      'marketVolatilityInApp': marketVolatilityInApp,
      'marketVolatilityThresholdPct': marketVolatilityThresholdPct,
      'securityLoginPush': securityLoginPush,
      'securityLoginEmail': securityLoginEmail,
      'tradingFillPush': tradingFillPush,
      'tradingFillInApp': tradingFillInApp,
      'liquidationRiskPush': liquidationRiskPush,
      'liquidationRiskInApp': liquidationRiskInApp,
      'assetTransferPush': assetTransferPush,
      'assetTransferInApp': assetTransferInApp,
      'c2cOrderPush': c2cOrderPush,
      'c2cOrderInApp': c2cOrderInApp,
      'telegramEnabled': telegramEnabled,
      'telegramSecurityAlert': telegramSecurityAlert,
      'telegramAssetTransfer': telegramAssetTransfer,
      'telegramLiquidationRisk': telegramLiquidationRisk,
      'telegramTradingFill': telegramTradingFill,
      'telegramC2cOrder': telegramC2cOrder,
      'telegramMarketVolatility': telegramMarketVolatility,
      'telegramKycStatus': telegramKycStatus,
    };
  }

  NotificationPreferences copyWith({
    bool? marketVolatilityPush,
    bool? marketVolatilityInApp,
    double? marketVolatilityThresholdPct,
    bool? securityLoginPush,
    bool? securityLoginEmail,
    bool? tradingFillPush,
    bool? tradingFillInApp,
    bool? liquidationRiskPush,
    bool? liquidationRiskInApp,
    bool? assetTransferPush,
    bool? assetTransferInApp,
    bool? c2cOrderPush,
    bool? c2cOrderInApp,
    bool? telegramEnabled,
    bool? telegramSecurityAlert,
    bool? telegramAssetTransfer,
    bool? telegramLiquidationRisk,
    bool? telegramTradingFill,
    bool? telegramC2cOrder,
    bool? telegramMarketVolatility,
    bool? telegramKycStatus,
  }) {
    return NotificationPreferences(
      marketVolatilityPush: marketVolatilityPush ?? this.marketVolatilityPush,
      marketVolatilityInApp: marketVolatilityInApp ?? this.marketVolatilityInApp,
      marketVolatilityThresholdPct: marketVolatilityThresholdPct ?? this.marketVolatilityThresholdPct,
      securityLoginPush: securityLoginPush ?? this.securityLoginPush,
      securityLoginEmail: securityLoginEmail ?? this.securityLoginEmail,
      tradingFillPush: tradingFillPush ?? this.tradingFillPush,
      tradingFillInApp: tradingFillInApp ?? this.tradingFillInApp,
      liquidationRiskPush: liquidationRiskPush ?? this.liquidationRiskPush,
      liquidationRiskInApp: liquidationRiskInApp ?? this.liquidationRiskInApp,
      assetTransferPush: assetTransferPush ?? this.assetTransferPush,
      assetTransferInApp: assetTransferInApp ?? this.assetTransferInApp,
      c2cOrderPush: c2cOrderPush ?? this.c2cOrderPush,
      c2cOrderInApp: c2cOrderInApp ?? this.c2cOrderInApp,
      telegramEnabled: telegramEnabled ?? this.telegramEnabled,
      telegramSecurityAlert: telegramSecurityAlert ?? this.telegramSecurityAlert,
      telegramAssetTransfer: telegramAssetTransfer ?? this.telegramAssetTransfer,
      telegramLiquidationRisk: telegramLiquidationRisk ?? this.telegramLiquidationRisk,
      telegramTradingFill: telegramTradingFill ?? this.telegramTradingFill,
      telegramC2cOrder: telegramC2cOrder ?? this.telegramC2cOrder,
      telegramMarketVolatility: telegramMarketVolatility ?? this.telegramMarketVolatility,
      telegramKycStatus: telegramKycStatus ?? this.telegramKycStatus,
    );
  }
}

// ----------------- 网格策略机器人模型 -----------------
class GridStrategyRecord {
  const GridStrategyRecord({
    required this.strategyId,
    required this.userId,
    required this.instrumentId,
    required this.productLine,
    required this.lowerPriceTicks,
    required this.upperPriceTicks,
    required this.gridCount,
    required this.isArithmetic,
    required this.totalInvestmentUnits,
    required this.status,
    required this.totalProfitUnits,
    required this.matchedTradeCount,
    required this.createdAt,
  });

  factory GridStrategyRecord.fromJson(Map<String, dynamic> json) {
    return GridStrategyRecord(
      strategyId: json['strategyId'] is num ? (json['strategyId'] as num).toInt() : int.tryParse('${json['strategyId']}') ?? 0,
      userId: json['userId'] is num ? (json['userId'] as num).toInt() : int.tryParse('${json['userId']}') ?? 0,
      instrumentId: json['instrumentId']?.toString() ?? '',
      productLine: json['productLine']?.toString() ?? 'SPOT',
      lowerPriceTicks: json['lowerPriceTicks'] is num ? (json['lowerPriceTicks'] as num).toInt() : int.tryParse('${json['lowerPriceTicks']}') ?? 0,
      upperPriceTicks: json['upperPriceTicks'] is num ? (json['upperPriceTicks'] as num).toInt() : int.tryParse('${json['upperPriceTicks']}') ?? 0,
      gridCount: json['gridCount'] is num ? (json['gridCount'] as num).toInt() : int.tryParse('${json['gridCount']}') ?? 10,
      isArithmetic: json['isArithmetic'] == true || json['isArithmetic']?.toString() == 'true',
      totalInvestmentUnits: json['totalInvestmentUnits'] is num ? (json['totalInvestmentUnits'] as num).toInt() : int.tryParse('${json['totalInvestmentUnits']}') ?? 0,
      status: json['status']?.toString() ?? 'RUNNING',
      totalProfitUnits: json['totalProfitUnits'] is num ? (json['totalProfitUnits'] as num).toInt() : int.tryParse('${json['totalProfitUnits']}') ?? 0,
      matchedTradeCount: json['matchedTradeCount'] is num ? (json['matchedTradeCount'] as num).toInt() : int.tryParse('${json['matchedTradeCount']}') ?? 0,
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  final int strategyId;
  final int userId;
  final String instrumentId;
  final String productLine;
  final int lowerPriceTicks;
  final int upperPriceTicks;
  final int gridCount;
  final bool isArithmetic;
  final int totalInvestmentUnits;
  final String status;
  final int totalProfitUnits;
  final int matchedTradeCount;
  final String createdAt;
}

// ----------------- VIP 阶梯费率与成长模型 -----------------
class VipTierModel {
  const VipTierModel({
    required this.tierLevel,
    required this.tierCode,
    required this.min30DayVolumeUsd,
    required this.makerFeeRatePpm,
    required this.takerFeeRatePpm,
  });

  factory VipTierModel.fromJson(Map<String, dynamic> json) {
    return VipTierModel(
      tierLevel: json['tierLevel'] is num ? (json['tierLevel'] as num).toInt() : int.tryParse('${json['tierLevel']}') ?? 0,
      tierCode: json['tierCode']?.toString() ?? 'VIP0',
      min30DayVolumeUsd: json['min30DayVolumeUsd'] is num ? (json['min30DayVolumeUsd'] as num).toDouble() : double.tryParse('${json['min30DayVolumeUsd']}') ?? 0.0,
      makerFeeRatePpm: json['makerFeeRatePpm'] is num ? (json['makerFeeRatePpm'] as num).toInt() : int.tryParse('${json['makerFeeRatePpm']}') ?? 100,
      takerFeeRatePpm: json['takerFeeRatePpm'] is num ? (json['takerFeeRatePpm'] as num).toInt() : int.tryParse('${json['takerFeeRatePpm']}') ?? 150,
    );
  }

  final int tierLevel;
  final String tierCode;
  final double min30DayVolumeUsd;
  final int makerFeeRatePpm;
  final int takerFeeRatePpm;
}

class UserVipStatusModel {
  const UserVipStatusModel({
    required this.userId,
    required this.currentTierLevel,
    required this.currentTierCode,
    required this.makerFeeRatePpm,
    required this.takerFeeRatePpm,
    required this.rolling30DayVolumeUsd,
    required this.nextTierMinVolumeUsd,
    required this.volumeNeededForNextTier,
  });

  factory UserVipStatusModel.fromJson(Map<String, dynamic> json) {
    return UserVipStatusModel(
      userId: json['userId'] is num ? (json['userId'] as num).toInt() : int.tryParse('${json['userId']}') ?? 0,
      currentTierLevel: json['currentTierLevel'] is num ? (json['currentTierLevel'] as num).toInt() : int.tryParse('${json['currentTierLevel']}') ?? 0,
      currentTierCode: json['currentTierCode']?.toString() ?? 'VIP0',
      makerFeeRatePpm: json['makerFeeRatePpm'] is num ? (json['makerFeeRatePpm'] as num).toInt() : int.tryParse('${json['makerFeeRatePpm']}') ?? 100,
      takerFeeRatePpm: json['takerFeeRatePpm'] is num ? (json['takerFeeRatePpm'] as num).toInt() : int.tryParse('${json['takerFeeRatePpm']}') ?? 150,
      rolling30DayVolumeUsd: json['rolling30DayVolumeUsd'] is num ? (json['rolling30DayVolumeUsd'] as num).toDouble() : double.tryParse('${json['rolling30DayVolumeUsd']}') ?? 0.0,
      nextTierMinVolumeUsd: json['nextTierMinVolumeUsd'] is num ? (json['nextTierMinVolumeUsd'] as num).toDouble() : double.tryParse('${json['nextTierMinVolumeUsd']}') ?? 0.0,
      volumeNeededForNextTier: json['volumeNeededForNextTier'] is num ? (json['volumeNeededForNextTier'] as num).toDouble() : double.tryParse('${json['volumeNeededForNextTier']}') ?? 0.0,
    );
  }

  final int userId;
  final int currentTierLevel;
  final String currentTierCode;
  final int makerFeeRatePpm;
  final int takerFeeRatePpm;
  final double rolling30DayVolumeUsd;
  final double nextTierMinVolumeUsd;
  final double volumeNeededForNextTier;
}

// ----------------- 主子账户模型 -----------------
class SubAccountModel {
  const SubAccountModel({
    required this.id,
    required this.parentUserId,
    required this.subUserId,
    required this.subAccountName,
    required this.permissions,
    required this.status,
    required this.createdAt,
  });

  factory SubAccountModel.fromJson(Map<String, dynamic> json) {
    return SubAccountModel(
      id: json['id'] is num ? (json['id'] as num).toInt() : int.tryParse('${json['id']}') ?? 0,
      parentUserId: json['parentUserId'] is num ? (json['parentUserId'] as num).toInt() : int.tryParse('${json['parentUserId']}') ?? 0,
      subUserId: json['subUserId'] is num ? (json['subUserId'] as num).toInt() : int.tryParse('${json['subUserId']}') ?? 0,
      subAccountName: json['subAccountName']?.toString() ?? '',
      permissions: json['permissions']?.toString() ?? 'TRADING',
      status: json['status']?.toString() ?? 'ACTIVE',
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  final int id;
  final int parentUserId;
  final int subUserId;
  final String subAccountName;
  final String permissions;
  final String status;
  final String createdAt;
}

class SubAccountTransferResult {
  const SubAccountTransferResult({
    required this.transferId,
    required this.fromUserId,
    required this.toUserId,
    required this.asset,
    required this.amountUnits,
    required this.status,
    required this.timestamp,
  });

  factory SubAccountTransferResult.fromJson(Map<String, dynamic> json) {
    return SubAccountTransferResult(
      transferId: json['transferId']?.toString() ?? '',
      fromUserId: json['fromUserId'] is num ? (json['fromUserId'] as num).toInt() : int.tryParse('${json['fromUserId']}') ?? 0,
      toUserId: json['toUserId'] is num ? (json['toUserId'] as num).toInt() : int.tryParse('${json['toUserId']}') ?? 0,
      asset: json['asset']?.toString() ?? 'USDT',
      amountUnits: json['amountUnits'] is num ? (json['amountUnits'] as num).toInt() : int.tryParse('${json['amountUnits']}') ?? 0,
      status: json['status']?.toString() ?? 'SUCCESS',
      timestamp: json['timestamp']?.toString() ?? '',
    );
  }

  final String transferId;
  final int fromUserId;
  final int toUserId;
  final String asset;
  final int amountUnits;
  final String status;
  final String timestamp;
}

// ----------------- 默克尔树资产储备证明模型 -----------------
class PorSnapshotModel {
  const PorSnapshotModel({
    required this.snapshotId,
    required this.rootHash,
    required this.totalLiabilityUsd,
    required this.totalReserveUsd,
    required this.reserveRatioPpm,
    required this.totalUserCount,
    required this.snapshotTime,
  });

  factory PorSnapshotModel.fromJson(Map<String, dynamic> json) {
    return PorSnapshotModel(
      snapshotId: json['snapshotId']?.toString() ?? '',
      rootHash: json['rootHash']?.toString() ?? '',
      totalLiabilityUsd: json['totalLiabilityUsd'] is num ? (json['totalLiabilityUsd'] as num).toDouble() : double.tryParse('${json['totalLiabilityUsd']}') ?? 0.0,
      totalReserveUsd: json['totalReserveUsd'] is num ? (json['totalReserveUsd'] as num).toDouble() : double.tryParse('${json['totalReserveUsd']}') ?? 0.0,
      reserveRatioPpm: json['reserveRatioPpm'] is num ? (json['reserveRatioPpm'] as num).toInt() : int.tryParse('${json['reserveRatioPpm']}') ?? 1000000,
      totalUserCount: json['totalUserCount'] is num ? (json['totalUserCount'] as num).toInt() : int.tryParse('${json['totalUserCount']}') ?? 0,
      snapshotTime: json['snapshotTime']?.toString() ?? '',
    );
  }

  final String snapshotId;
  final String rootHash;
  final double totalLiabilityUsd;
  final double totalReserveUsd;
  final int reserveRatioPpm;
  final int totalUserCount;
  final String snapshotTime;
}

class MerkleProofStepModel {
  const MerkleProofStepModel({
    required this.siblingHash,
    required this.isRightSibling,
  });

  factory MerkleProofStepModel.fromJson(Map<String, dynamic> json) {
    return MerkleProofStepModel(
      siblingHash: json['siblingHash']?.toString() ?? '',
      isRightSibling: json['isRightSibling'] == true || json['isRightSibling']?.toString() == 'true',
    );
  }

  Map<String, dynamic> toJson() => {
    'siblingHash': siblingHash,
    'isRightSibling': isRightSibling,
  };

  final String siblingHash;
  final bool isRightSibling;
}

class UserPorProofModel {
  const UserPorProofModel({
    required this.userId,
    required this.snapshotId,
    required this.rootHash,
    required this.userLiabilityUsd,
    required this.userLiabilityUsdRaw,
    required this.userNonce,
    required this.proofPath,
    required this.snapshotTime,
  });

  factory UserPorProofModel.fromJson(Map<String, dynamic> json) {
    final list = json['proofPath'] is List ? json['proofPath'] as List : const [];
    final rawLiability = json['userLiabilityUsd']?.toString() ?? '0';
    return UserPorProofModel(
      userId: json['userId'] is num ? (json['userId'] as num).toInt() : int.tryParse('${json['userId']}') ?? 0,
      snapshotId: json['snapshotId']?.toString() ?? '',
      rootHash: json['rootHash']?.toString() ?? '',
      userLiabilityUsd: json['userLiabilityUsd'] is num ? (json['userLiabilityUsd'] as num).toDouble() : double.tryParse(rawLiability) ?? 0.0,
      userLiabilityUsdRaw: rawLiability,
      userNonce: json['userNonce']?.toString() ?? '',
      proofPath: list.map((item) => MerkleProofStepModel.fromJson(item as Map<String, dynamic>)).toList(),
      snapshotTime: json['snapshotTime']?.toString() ?? '',
    );
  }

  final int userId;
  final String snapshotId;
  final String rootHash;
  final double userLiabilityUsd;
  final String userLiabilityUsdRaw;
  final String userNonce;
  final List<MerkleProofStepModel> proofPath;
  final String snapshotTime;
}

class VerifyPorResult {
  const VerifyPorResult({
    required this.valid,
    required this.computedRootHash,
    required this.expectedRootHash,
  });

  factory VerifyPorResult.fromJson(Map<String, dynamic> json) {
    return VerifyPorResult(
      valid: json['valid'] == true || json['valid']?.toString() == 'true',
      computedRootHash: json['computedRootHash']?.toString() ?? '',
      expectedRootHash: json['expectedRootHash']?.toString() ?? '',
    );
  }

  final bool valid;
  final String computedRootHash;
  final String expectedRootHash;
}

