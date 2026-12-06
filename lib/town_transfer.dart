import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'online_duel_api.dart' show duelEndpoint;
import 'progress.dart';

final transferCodePattern = RegExp(r'^[0-9a-f]{32}$');
const transferMaxSaveBytes = 128 * 1024;
const _maxHttpBytes = 1024 * 1024;

class TransferException implements Exception {
  const TransferException(this.status);
  final int status;
  @override
  String toString() => 'Transfer HTTP $status';
}

typedef TransferTransport = Future<Map<String, dynamic>> Function(
  String path, Map<String, Object> body, String? code,
);

class TownTransferApi {
  TownTransferApi({TransferTransport? transport})
    : _transport = transport ?? _request;

  final TransferTransport _transport;

  Future<({String code, DateTime expires})> create(Progress progress) async {
    final save = progress.encode();
    if (utf8.encode(save).length > transferMaxSaveBytes) {
      throw const FormatException('Transfer save too large');
    }
    final result = await _transport('/v1/transfers', {'save': save}, null);
    final code = result['code'];
    final expires = result['expiresAt'];
    if (result.length != 2 || code is! String ||
        !transferCodePattern.hasMatch(code) || expires is! int || expires <= 0) {
      throw const FormatException('Invalid transfer creation response');
    }
    return (code: code, expires: DateTime.fromMillisecondsSinceEpoch(expires * 1000));
  }

  Future<Progress> fetch(String code) async {
    if (!transferCodePattern.hasMatch(code)) {
      throw const FormatException('Invalid transfer code');
    }
    final result = await _transport('/v1/transfers/restore', {}, code);
    final save = result['save'];
    if (result.length != 1 || save is! String ||
        utf8.encode(save).length > transferMaxSaveBytes) {
      throw const FormatException('Invalid transfer response');
    }
    return Progress.decode(save);
  }

  static Future<Map<String, dynamic>> _request(
    String path, Map<String, Object> body, String? code,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(Uri.parse(duelEndpoint).resolve(path))
          .timeout(const Duration(seconds: 15));
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      if (code != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $code');
      }
      request.write(jsonEncode(body));
      final response = await request.close().timeout(const Duration(seconds: 15));
      final expected = code == null ? 201 : 200;
      if (response.statusCode != expected) {
        throw TransferException(response.statusCode);
      }
      if (response.headers.contentType?.mimeType != 'application/json') {
        throw const FormatException('Unexpected transfer content type');
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 15))) {
        if (bytes.length + chunk.length > _maxHttpBytes) {
          throw const FormatException('Transfer response too large');
        }
        bytes.addAll(chunk);
      }
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } finally {
      client.close(force: true);
    }
  }
}

class TownTransferPage extends StatefulWidget {
  const TownTransferPage({
    super.key, required this.controller, required this.validate, this.api,
  });

  final ProgressController controller;
  final void Function(Progress) validate;
  final TownTransferApi? api;

  @override
  State<TownTransferPage> createState() => _TownTransferPageState();
}

class _TownTransferPageState extends State<TownTransferPage> {
  late final _api = widget.api ?? TownTransferApi();
  final _input = TextEditingController();
  bool _busy = false;
  ({String code, DateTime expires})? _issued;
  Progress? _preview;
  Progress? _expected;
  Object? _error;
  StackTrace? _stack;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; _stack = null; });
    try {
      await action();
    } catch (error, stack) {
      if (mounted) setState(() { _error = error; _stack = stack; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() => _run(() async {
    final current = widget.controller.progress;
    if (current == null || widget.controller.busy || widget.controller.failure != null) {
      throw StateError('Progress not ready');
    }
    final issued = await _api.create(current);
    if (mounted) setState(() => _issued = issued);
  });

  Future<void> _fetch() => _run(() async {
    setState(() { _preview = null; _expected = null; });
    final imported = await _api.fetch(_input.text.trim());
    if (!mounted) return;
    widget.validate(imported);
    imported.onDay(widget.controller.clock());
    final expected = widget.controller.progress;
    if (expected == null || widget.controller.failure != null || widget.controller.busy) {
      throw StateError('Progress not ready');
    }
    setState(() { _preview = imported; _expected = expected; });
  });

  Future<void> _restore() => _run(() async {
    final imported = _preview!;
    widget.validate(imported);
    if (!await widget.controller.restoreTransfer(imported, expected: _expected!)) {
      final failure = widget.controller.failure;
      if (failure != null) Error.throwWithStackTrace(failure.error, failure.stackTrace);
      throw StateError('Progress changed; check the code again');
    }
    if (!mounted) return;
    // The write is complete; returning to the home screen cannot lose it.
    Navigator.of(context).pop(true);
  });

  String get _errorMessage {
    final error = _error;
    if (error is TransferException && error.status == 404) {
      return 'コードが見つからないか、有効期限が切れています。';
    }
    if (error is FormatException) return 'コードまたは引き継ぎデータの形式を確認してください。';
    return '処理できませんでした。現在の記録を確認し、原因を解消してください。';
  }

  @override
  Widget build(BuildContext context) {
    final issued = _issued;
    final preview = _preview;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('まちのお引っ越し')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('今のまちを、新しい端末でも。', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              const Text('古い端末でコードを発行し、新しい端末で入力してください。発行した時点の住民・ことほぎ・記録・お話を引き継ぎます。'),
              const SizedBox(height: 12),
              const Text('発行すると名前やセルフケアの達成履歴などの記録がAWSに一時保存されます。コードは7日間有効で、知っている人は復元できます。公開せず大切に保管してください。旧端末のデータは消えません。'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _create,
                child: const Text('引き継ぎコードを発行する'),
              ),
              if (issued != null) ...[
                SelectableText(issued.code, style: const TextStyle(fontSize: 20)),
                Text('有効期限：${issued.expires.toLocal()}'),
                OutlinedButton(
                  onPressed: _busy ? null : () => _run(() async {
                    await Clipboard.setData(ClipboardData(text: issued.code));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('コードをコピーしました')),
                      );
                    }
                  }),
                  child: const Text('コードをコピー'),
                ),
              ],
              const SizedBox(height: 24),
              const Divider(),
              const Text('新しい端末で復元する', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              TextField(
                controller: _input,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: '引き継ぎコード（32文字）'),
                onChanged: (_) => setState(() { _preview = null; _expected = null; }),
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _busy ? null : _fetch, child: const Text('引き継ぎ内容を確認する')),
              if (preview != null) ...[
                Text('名前：${preview.playerName}'),
                Text('累計ことほぎ：${preview.points}'),
                Text('記録日：${preview.day}'),
                const Text('復元すると、この端末の現在のまちは引き継ぎデータで置き換わります。元に戻せません。'),
                FilledButton(
                  onPressed: _busy ? null : _restore,
                  child: const Text('今のデータを置き換えて復元する'),
                ),
              ],
              if (_busy) const Center(child: CircularProgressIndicator()),
              if (_error != null) ...[
                Text(_errorMessage, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                // Do not display the raw exception source: it may contain private save data.
                ExpansionTile(title: const Text('診断情報'), children: [
                  SelectableText('${_error.runtimeType}\n${_stack ?? ''}'),
                ]),
              ],
              const SizedBox(height: 12),
              const Text('道場の個別記録・オンライン対戦中の部屋は引き継ぎ対象外です。自動バックアップではありません。'),
            ],
          ),
        ),
      ),
    );
  }
}
