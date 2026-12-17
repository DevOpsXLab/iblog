import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../env.dart';

String _attr(String s) => const HtmlEscape(HtmlEscapeMode.attribute).convert(s);

/// Standalone page hosting a Cloudflare Turnstile widget that posts the token back.
String turnstileHtml(String siteKey, String lang, bool dark) => '''<!doctype html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;background:transparent;display:flex;justify-content:center}</style>
<script src="https://challenges.cloudflare.com/turnstile/v0/api.js?onload=ready&render=explicit" async defer></script>
<script>
function send(t){IBlog.postMessage(JSON.stringify({token:t}))}
function ready(){turnstile.render('#w',{sitekey:"${_attr(siteKey)}",language:"${_attr(lang)}",theme:"${dark ? 'dark' : 'light'}",
callback:function(t){send(t)},'expired-callback':function(){send('')},'error-callback':function(){send('')}})}
</script></head><body><div id="w"></div></body></html>''';

/// Turnstile check in a WebView. `onToken('')` means expired or failed.
/// Served from the web origin so the widget's hostname check passes.
class Turnstile extends StatefulWidget {
  const Turnstile({super.key, required this.siteKey, required this.lang, required this.dark, required this.onToken});
  final String siteKey;
  final String lang;
  final bool dark;
  final ValueChanged<String> onToken;

  @override
  State<Turnstile> createState() => _TurnstileState();
}

class _TurnstileState extends State<Turnstile> {
  late final WebViewController ctl = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.transparent)
    ..addJavaScriptChannel('IBlog', onMessageReceived: (m) {
      try {
        final t = (jsonDecode(m.message) as Map)['token'];
        widget.onToken(t is String ? t : '');
      } catch (_) {
        widget.onToken('');
      }
    })
    ..loadHtmlString(turnstileHtml(widget.siteKey, widget.lang, widget.dark), baseUrl: webOrigin);

  @override
  Widget build(BuildContext context) => SizedBox(height: 72, child: WebViewWidget(controller: ctl));
}
