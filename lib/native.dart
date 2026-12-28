import 'package:flutter/services.dart';

const _channel = MethodChannel('halo_lyrics/native');

/// Folder for saved lyrics and timing.
Future<String> storageDirectory() async => (await _channel.invokeMethod<String>('storageDirectory'))!;

Future<void> keepScreenOn(bool on) => _channel.invokeMethod('keepScreenOn', on);

Future<List<String>> romanize(List<String> lines, String mode) async =>
    (await _channel.invokeListMethod<String>('romanize', {'lines': lines, 'mode': mode}))!;
