import 'dart:convert';
import 'dart:typed_data';

/// SMDB v1（Surprising Market Data Binary v1）Dart 解码器，与 Gateway Java 与 Web TS 严格小端对齐。
final class SmdbCodec {
  SmdbCodec._();

  static const int msgCandlesList = 0x01;
  static const int msgCandleSingle = 0x02;
  static const int msgRecentTrades = 0x03;
  static const int msgWsEvent = 0x10;

  static const List<String> _productLines = [
    'SPOT',
    'LINEAR_PERPETUAL',
    'INVERSE_PERPETUAL',
    'LINEAR_DELIVERY',
    'INVERSE_DELIVERY',
    'OPTION',
  ];

  static const Map<int, String> _wsChannels = {
    1: 'candles',
    2: 'trades',
    3: 'depth',
    4: 'bookTicker',
    5: 'index',
    6: 'mark',
    7: 'funding',
    8: 'openInterest',
    9: 'marketList',
  };

  static bool isSmdb(List<int> bytes) {
    return bytes.length >= 5 &&
        bytes[0] == 0x53 &&
        bytes[1] == 0x4D &&
        bytes[2] == 0x00 &&
        bytes[3] == 0x01;
  }

  static Map<String, dynamic> decodeRest(Uint8List bytes) {
    if (!isSmdb(bytes)) {
      throw const FormatException('Invalid SMDB v1 binary payload');
    }
    final r = _Reader(bytes);
    r.skip(4);
    final msgType = r.readUint8();
    switch (msgType) {
      case msgCandlesList:
        final instrumentId = r.readString();
        final period = r.readString();
        final limit = r.readInt32();
        final count = r.readInt32();
        final candles = List<Map<String, dynamic>>.generate(
          count,
          (_) => _readCandle(r, instrumentId, period),
          growable: false,
        );
        return {
          'instrumentId': instrumentId,
          'period': period,
          'limit': limit,
          'candles': candles,
        };
      case msgCandleSingle:
        final instrumentId = r.readString();
        final period = r.readString();
        return _readCandle(r, instrumentId, period);
      case msgRecentTrades:
        final count = r.readInt32();
        final trades = List<Map<String, dynamic>>.generate(count, (_) {
          final tradeId = r.readString();
          final sequence = r.readInt64();
          final instrumentId = r.readString();
          final side = r.readUint8() == 1 ? 'SELL' : 'BUY';
          final price = r.readFloat64();
          final quantity = r.readFloat64();
          final quantitySteps = r.readInt64();
          final eventMs = r.readInt64();
          return {
            'tradeId': tradeId,
            'sequence': sequence,
            'instrumentId': instrumentId,
            'side': side,
            'price': price,
            'quantity': quantity,
            'quantitySteps': quantitySteps,
            'eventTime': DateTime.fromMillisecondsSinceEpoch(
              eventMs,
              isUtc: true,
            ).toIso8601String(),
          };
        }, growable: false);
        return {'trades': trades};
      default:
        throw FormatException('Unsupported SMDB REST msgType: $msgType');
    }
  }

  static Map<String, dynamic> decodeWsEvent(Uint8List bytes) {
    if (!isSmdb(bytes)) {
      throw const FormatException('Invalid SMDB v1 WebSocket binary frame');
    }
    final r = _Reader(bytes);
    r.skip(4);
    final msgType = r.readUint8();
    if (msgType != msgWsEvent) {
      throw FormatException('Unexpected SMDB WS msgType: $msgType');
    }
    final chCode = r.readUint8();
    final channel = _wsChannels[chCode];
    final plCode = r.readUint8();
    final productLine =
        plCode < _productLines.length ? _productLines[plCode] : null;
    final instrumentId = r.readString();
    final period = r.readString();
    final eventMs = r.readInt64();
    final eventTime = DateTime.fromMillisecondsSinceEpoch(
      eventMs,
      isUtc: true,
    ).toIso8601String();

    final Object? data;
    if (chCode == 1) {
      final version = r.readString();
      final entityId = r.readString();
      final candle = _readCandle(
        r,
        instrumentId,
        period.isNotEmpty ? period : entityId,
      );
      data = {'version': version, 'entityId': entityId, 'value': candle};
    } else if (chCode == 2) {
      final version = r.readString();
      final entityId = r.readString();
      final tradeId = r.readString();
      final tradeInstrumentId = r.readString();
      final priceTicks = r.readInt64();
      final quantitySteps = r.readInt64();
      final coreSequence = r.readString();
      final side = r.readUint8() == 1 ? 'SELL' : 'BUY';
      final tradeMs = r.readInt64();
      data = {
        'version': version,
        'entityId': entityId,
        'value': {
          'tradeId': tradeId,
          'instrumentId': tradeInstrumentId,
          'priceTicks': priceTicks,
          'quantitySteps': quantitySteps,
          'coreSequence': coreSequence,
          'side': side,
          'eventTime': DateTime.fromMillisecondsSinceEpoch(
            tradeMs,
            isUtc: true,
          ).toIso8601String(),
        },
      };
    } else if (chCode == 3) {
      final version = r.readString();
      final entityId = r.readString();
      final updateType = r.readUint8() == 1 ? 'DELTA' : 'SNAPSHOT';
      final sequence = r.readInt64().toString();
      final prevSeqRaw = r.readInt64();
      final previousSequence = prevSeqRaw == -1 ? null : prevSeqRaw.toString();
      final depth = r.readInt32();
      final bidCount = r.readInt32();
      final bids = List<Map<String, dynamic>>.generate(bidCount, (_) {
        return {
          'priceTicks': r.readInt64(),
          'quantitySteps': r.readInt64(),
          'orderCount': r.readInt64(),
        };
      }, growable: false);
      final askCount = r.readInt32();
      final asks = List<Map<String, dynamic>>.generate(askCount, (_) {
        return {
          'priceTicks': r.readInt64(),
          'quantitySteps': r.readInt64(),
          'orderCount': r.readInt64(),
        };
      }, growable: false);
      data = {
        'version': version,
        'entityId': entityId,
        'value': {
          'updateType': updateType,
          'sequence': sequence,
          'previousSequence': previousSequence,
          'depth': depth,
          'bids': bids,
          'asks': asks,
        },
      };
    } else if (chCode == 4) {
      final version = r.readString();
      final entityId = r.readString();
      Map<String, dynamic>? readLevel() => r.readUint8() == 1
          ? {
              'priceTicks': r.readInt64(),
              'quantitySteps': r.readInt64(),
              'orderCount': r.readInt64(),
            }
          : null;
      final bid = readLevel();
      final ask = readLevel();
      data = {
        'version': version,
        'entityId': entityId,
        'value': {'bid': bid, 'ask': ask},
      };
    } else if (chCode == 8) {
      final oiInstrument = r.readString();
      final ready = r.readUint8() == 1;
      final openInterestSteps = r.readInt64().toString();
      final sequence = r.readInt64().toString();
      data = ready
          ? {
              'instrumentId': oiInstrument,
              'status': 'READY',
              'openInterestSteps': openInterestSteps,
              'sequence': sequence,
            }
          : {'instrumentId': oiInstrument, 'status': 'UNAVAILABLE'};
    } else if (chCode == 9) {
      final count = r.readInt32();
      final quotes = List<Map<String, String>>.generate(
        count,
        (_) => {'instrumentId': r.readString(), 'price': r.readString()},
        growable: false,
      );
      data = {'quotes': quotes};
    } else {
      final bodyLen = r.readInt32();
      final bodyBytes = r.readBytes(bodyLen);
      data = bodyLen > 0 ? jsonDecode(utf8.decode(bodyBytes)) : null;
    }

    return <String, dynamic>{
      'op': 'event',
      'channel': ?channel,
      'productLine': ?productLine,
      if (instrumentId.isNotEmpty) 'instrumentId': instrumentId,
      if (period.isNotEmpty) 'period': period,
      'eventTime': eventTime,
      'data': data,
    };
  }

  static Map<String, dynamic> _readCandle(
    _Reader r,
    String instrumentId,
    String period,
  ) {
    final openMs = r.readInt64();
    final closeMs = r.readInt64();
    final openPrice = r.readFloat64();
    final highPrice = r.readFloat64();
    final lowPrice = r.readFloat64();
    final closePrice = r.readFloat64();
    final baseVolume = r.readFloat64();
    final quoteVolume = r.readFloat64();
    final tradeCount = r.readInt64();
    final status = r.readUint8() == 1 ? 'CLOSED' : 'PARTIAL';
    final updatedMs = r.readInt64();
    return {
      'instrumentId': instrumentId,
      'period': period,
      'openTime': DateTime.fromMillisecondsSinceEpoch(
        openMs,
        isUtc: true,
      ).toIso8601String(),
      'closeTime': DateTime.fromMillisecondsSinceEpoch(
        closeMs,
        isUtc: true,
      ).toIso8601String(),
      'openPrice': openPrice,
      'highPrice': highPrice,
      'lowPrice': lowPrice,
      'closePrice': closePrice,
      'baseVolume': baseVolume,
      'quoteVolume': quoteVolume,
      'tradeCount': tradeCount,
      'status': status,
      if (updatedMs > 0)
        'updatedAt': DateTime.fromMillisecondsSinceEpoch(
          updatedMs,
          isUtc: true,
        ).toIso8601String(),
    };
  }
}

final class _Reader {
  _Reader(this._bytes)
    : _view = ByteData.sublistView(_bytes);

  final Uint8List _bytes;
  final ByteData _view;
  int _offset = 0;

  void skip(int n) => _offset += n;

  int readUint8() {
    final v = _view.getUint8(_offset);
    _offset += 1;
    return v;
  }

  int readUint16() {
    final v = _view.getUint16(_offset, Endian.little);
    _offset += 2;
    return v;
  }

  int readInt32() {
    final v = _view.getInt32(_offset, Endian.little);
    _offset += 4;
    return v;
  }

  int readInt64() {
    final v = _view.getInt64(_offset, Endian.little);
    _offset += 8;
    return v;
  }

  double readFloat64() {
    final v = _view.getFloat64(_offset, Endian.little);
    _offset += 8;
    return v;
  }

  String readString() {
    final len = readUint16();
    if (len == 0) return '';
    final slice = _bytes.sublist(_offset, _offset + len);
    _offset += len;
    return utf8.decode(slice);
  }

  Uint8List readBytes(int len) {
    final slice = Uint8List.sublistView(_bytes, _offset, _offset + len);
    _offset += len;
    return slice;
  }
}
