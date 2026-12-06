import 'dart:convert';

import 'package:core/core.dart';

/// Encodes a [PairingOffer] as a `codefusion://pair#offer=...` link.
class PairingCodec {
  static String encodeOfferFragment(PairingOffer offer) {
    final jsonBytes = utf8.encode(jsonEncode(offer.toJson()));
    return 'codefusion://pair#offer=${base64UrlEncode(jsonBytes)}';
  }

  static PairingOffer decodeOfferFragment(String uriString) {
    final uri = Uri.parse(uriString);
    final fragment = uri.fragment;
    if (!fragment.startsWith('offer=')) {
      throw const FormatException('Missing #offer= fragment');
    }
    final b64 = fragment.substring('offer='.length);
    final decoded = utf8.decode(base64Url.decode(b64));
    final jsonMap = (jsonDecode(decoded) as Map).cast<String, Object?>();
    return PairingOffer.fromJson(jsonMap);
  }
}
