import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:xvanFieldOpt/Constants.dart';

class CustomerChangesScreen extends StatefulWidget {
  final int customerId;
  final String customerName;
  const CustomerChangesScreen({
    super.key,
    required this.customerId,
    required this.customerName,
  });

  @override
  State<CustomerChangesScreen> createState() => _CustomerChangesScreenState();
}

class _CustomerChangesScreenState extends State<CustomerChangesScreen> {
  bool _loading = true;
  bool _refreshing = false;

  List<Map<String, dynamic>> _messages = [];
  Map<int, List<Map<String, dynamic>>> _trackingByMsgId = {};

  String? _error;
  String? _errorDetails;

  Uri get _url => Uri.parse(AppGlobals.baseUrlGetRecords18);

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Map<String, String> _headers() {
    return {
      "Content-Type": "application/json",
      // if (AppGlobals.includeApiKey) "apikey": AppGlobals.apiKey,
    };
  }

  Future<void> _fetch({bool isRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      _error = null;
      _errorDetails = null;
      if (isRefresh) {
        _refreshing = true;
      } else {
        _loading = true;
      }
    });

    try {
      // 1) fetch mail.message for this partner
      final msgBody = {
        "jsonrpc": "2.0",
        "params": {
          "model": "mail.message",
          "fields": ["id", "date", "author_id", "body", "tracking_value_ids"],
          "domain": [
            ["model", "=", "res.partner"],
            ["res_id", "=", widget.customerId],
          ],
          "sudo": 1,
          "limit": 200,
        }
      };

      final msgResp = await http
          .post(_url, headers: _headers(), body: jsonEncode(msgBody))
          .timeout(const Duration(seconds: 25));
      _ensureHttpOk(msgResp);

      final msgJson = _safeJson(msgResp.body);
      _ensureRpcOk(msgJson, phase: "messages");

      final List rawMsgs = (msgJson["result"]["response"] as List?) ?? [];
      final msgs = rawMsgs.map((e) => Map<String, dynamic>.from(e as Map)).toList();

      // collect all tracking ids
      final Set<int> trackingIds = {};
      for (final m in msgs) {
        final tv = m["tracking_value_ids"];
        if (tv is List && tv.isNotEmpty) {
          for (final x in tv) {
            if (x is int) trackingIds.add(x);
          }
        }
      }

      Map<int, List<Map<String, dynamic>>> grouped = {};
      if (trackingIds.isNotEmpty) {
        // 2) fetch mail.tracking.value using the columns you provided
        final tvBody = {
          "jsonrpc": "2.0",
          "params": {
            "model": "mail.tracking.value",
            "fields": [
              "id",
              "mail_message_id",
              "field_id",         // many2one to ir.model.fields
              "field_info",       // jsonb: contains 'string', 'name', 'type', etc.
              "currency_id",
              "old_value_integer",
              "old_value_float",
              "old_value_char",
              "old_value_text",
              "old_value_datetime",
              "new_value_integer",
              "new_value_float",
              "new_value_char",
              "new_value_text",
              "new_value_datetime",
              "create_date"
            ],
            "domain": [["id", "in", trackingIds.toList()]],
            "sudo": 1,
            "limit": 1000,
          }
        };

        final tvResp = await http
            .post(_url, headers: _headers(), body: jsonEncode(tvBody))
            .timeout(const Duration(seconds: 25));
        _ensureHttpOk(tvResp);

        final tvJson = _safeJson(tvResp.body);
        _ensureRpcOk(tvJson, phase: "tracking");

        final List tvList = (tvJson["result"]["response"] as List?) ?? [];
        for (final r in tvList) {
          final row = Map<String, dynamic>.from(r as Map);
          // normalize mail_message_id into an int
          final mm = row["mail_message_id"];
          int? msgId;
          if (mm is List && mm.isNotEmpty) {
            msgId = mm.first is int ? mm.first as int : null;
          } else if (mm is int) {
            msgId = mm;
          }
          if (msgId != null) {
            grouped.putIfAbsent(msgId, () => []).add(row);
          }
        }
      }

      // sort messages DESC
      msgs.sort((a, b) => ((b["id"] ?? 0) as int).compareTo((a["id"] ?? 0) as int));

      if (!mounted) return;
      setState(() {
        _messages = msgs;
        _trackingByMsgId = grouped;
      });
    } on SocketException catch (e) {
      _setError(tr("network_error_try_again"), "SocketException: ${e.message}");
    } on TimeoutException catch (e) {
      _setError(tr("request_timed_out"), "TimeoutException: ${e.message}");
    } on FormatException catch (e) {
      _setError(tr("bad_response_format"), "FormatException: ${e.message}");
    } on HttpException catch (e) {
      _setError(tr("server_unreachable"), "HttpException: ${e.message}");
    } catch (e, st) {
      _setError(tr("failed_to_load_data"), "Unexpected: $e\n$st");
    } finally {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _refreshing = false;
      });
    }
  }

  void _ensureHttpOk(http.Response resp) {
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final sample = resp.body.length > 500 ? "${resp.body.substring(0, 500)}…" : resp.body;
      throw HttpException("HTTP ${resp.statusCode}. Body sample: $sample");
    }
  }

  Map<String, dynamic> _safeJson(String body) {
    final parsed = jsonDecode(body);
    if (parsed is Map<String, dynamic>) return parsed;
    throw const FormatException("Top-level JSON is not an object");
  }

  void _ensureRpcOk(Map<String, dynamic> json, {required String phase}) {
    final status = json["result"]?["status"];
    if (status != 200) {
      final err = json["error"] ?? json["result"]?["error"];
      throw Exception("RPC status != 200 in $phase. Error: $err");
    }
  }

  void _setError(String friendly, String details) {
    setState(() {
      _error = friendly;
      _errorDetails = details;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendly)));
  }

  String _authorName(dynamic author) {
    if (author is List && author.length > 1) return author[1].toString();
    return tr("unknown");
  }

  String _stripHtml(String? html) {
    if (html == null) return "";
    return html.replaceAll(RegExp(r"<[^>]*>"), "").replaceAll("&nbsp;", " ").trim();
  }

  // Parse field_info (jsonb). It can arrive as Map or JSON string.
  Map<String, dynamic> _asFieldInfo(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is String && v.isNotEmpty) {
      try {
        final obj = jsonDecode(v);
        if (obj is Map<String, dynamic>) return obj;
      } catch (_) {}
    }
    return const {};
  }

  String _fieldLabel(Map<String, dynamic> row) {
    final Map<String, dynamic> fi = _asFieldInfo(row["field_info"]);
    final String? label = (fi["string"] ?? fi["label"] ?? fi["display_name"] ?? fi["name"])?.toString();
    if (label != null && label.isNotEmpty) return label;
    final f = row["field_id"];
    if (f is List && f.length > 1) return f[1].toString(); // fallback to ir.model.fields display_name
    return tr("unknown");
  }

  String _fmtDateTime(dynamic v) {
    if (v == null) return "";
    // v is typically "YYYY-MM-DD HH:mm:ss"
    final s = v.toString();
    try {
      final dt = DateTime.parse(s); // treat as UTC/naive; adapt if needed
      return DateFormat.yMd().add_jm().format(dt);
    } catch (_) {
      return s;
    }
  }

  // Decide which value to show based on available columns and field type (from field_info)
  String _extractValue(Map<String, dynamic> row, String base) {
    final fi = _asFieldInfo(row["field_info"]);
    final typ = (fi["type"] ?? "").toString();

    dynamic v;

    // Priority by column presence
    if (row["${base}_char"] != null && row["${base}_char"].toString().isNotEmpty) {
      v = row["${base}_char"];
    } else if (row["${base}_text"] != null && row["${base}_text"].toString().isNotEmpty) {
      v = row["${base}_text"];
    } else if (row["${base}_datetime"] != null) {
      return _fmtDateTime(row["${base}_datetime"]);
    } else if (row["${base}_float"] != null) {
      final d = (row["${base}_float"] as num).toDouble();
      // If monetary/float with currency, keep 2 decimals (you can enhance with currency symbol if desired)
      return d.toStringAsFixed(2);
    } else if (row["${base}_integer"] != null) {
      v = row["${base}_integer"];
    }

    // Special case for booleans (Odoo often tracks as integers 0/1 or char)
    if (typ == "boolean" && v != null) {
      final s = v.toString().trim().toLowerCase();
      if (s == "1" || s == "true") return tr("yes");
      if (s == "0" || s == "false") return tr("no");
    }

    return v?.toString() ?? "";
  }

  Future<void> _onRefresh() => _fetch(isRefresh: true);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:
        Text("${tr("changes")} – ${widget.customerName}", overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: tr("refresh"),
            icon: const Icon(Icons.refresh),
            onPressed: () => _fetch(isRefresh: true),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _ErrorView(
        message: _error!,
        details: _errorDetails,
        onRetry: () => _fetch(isRefresh: true),
      )
          : _messages.isEmpty
          ? Center(child: Text(tr("no_changes")))
          : RefreshIndicator(
        onRefresh: _onRefresh,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          itemCount: _messages.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final m = _messages[i];
            final msgId = m["id"] as int;
            final author = _authorName(m["author_id"]);
            final dateStr = (m["date"] ?? "").toString();
            final track = _trackingByMsgId[msgId] ?? const [];

            return Card(
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            author,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          dateStr,
                          style: const TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (track.isNotEmpty)
                      ...track.map((r) {
                        final field = _fieldLabel(r);
                        final oldV = _extractValue(r, "old_value");
                        final newV = _extractValue(r, "new_value");
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.edit, size: 14),
                              const SizedBox(width: 6),
                              Expanded(child: Text("$field: $oldV  →  $newV")),
                            ],
                          ),
                        );
                      }),
                    if (track.isEmpty)
                      Text(
                        _stripHtml(m["body"]?.toString()),
                        style: const TextStyle(fontSize: 14),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: _refreshing ? const LinearProgressIndicator(minHeight: 2) : null,
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final String? details;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.onRetry,
    this.details,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.red[50],
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        message,
                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: Text(tr("retry")),
                    ),
                  ],
                ),
                if (details != null && details!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    leading: const Icon(Icons.info_outline),
                    title: Text(tr("error_details")),
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: SelectableText(
                          details!,
                          style: const TextStyle(fontFamily: "monospace"),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 300),
      ],
    );
  }
}
