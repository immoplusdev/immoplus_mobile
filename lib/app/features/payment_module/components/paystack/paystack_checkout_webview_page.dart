import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:immoplus/app/design_system/design_system.dart';

/// Raison de fermeture de la WebView Paystack.
///
/// Ne sert jamais à déduire le statut du paiement (seul `POST /payments/paystack/verify/{ref}`
/// fait foi), mais permet de savoir si le client a atteint l'URL de callback
/// ou s'il a annulé / fermé manuellement.
enum PaystackWebViewCloseReason {
  callbackReached,
  cancelledByUser,
}

/// WebView hébergeant la page de checkout Paystack (carte Visa / Mastercard + 3-D Secure).
class PaystackCheckoutWebViewPage extends StatefulWidget {
  const PaystackCheckoutWebViewPage({
    super.key,
    required this.authorizationUrl,
  });

  final String authorizationUrl;

  @override
  State<PaystackCheckoutWebViewPage> createState() =>
      _PaystackCheckoutWebViewPageState();
}

class _PaystackCheckoutWebViewPageState
    extends State<PaystackCheckoutWebViewPage> {
  double _progress = 0;
  bool _didClose = false;

  late final String _apiBaseUrl =
      (dotenv.env['API_BASE_URL'] ?? '').trim().replaceAll(RegExp(r'/$'), '');
  late final String _paystackReturnUrl =
      (dotenv.env['PAYSTACK_RETURN_URL'] ?? '')
          .trim()
          .replaceAll(RegExp(r'/$'), '');

  final InAppWebViewSettings _settings = InAppWebViewSettings(
    javaScriptEnabled: true,
    domStorageEnabled: true,
    useShouldOverrideUrlLoading: true,
    mediaPlaybackRequiresUserGesture: false,
    allowsInlineMediaPlayback: true,
    transparentBackground: false,
  );

  PaystackWebViewCloseReason? _classifyInterceptedUrl(String url) {
    if (url.isEmpty) return null;

    if (url.startsWith('https://standard.paystack.co/close')) {
      return PaystackWebViewCloseReason.cancelledByUser;
    }

    if (_apiBaseUrl.isNotEmpty &&
        url.startsWith('$_apiBaseUrl/payments/paystack/callback')) {
      return PaystackWebViewCloseReason.callbackReached;
    }

    if (_paystackReturnUrl.isNotEmpty &&
        url.startsWith('$_paystackReturnUrl/payment/')) {
      return PaystackWebViewCloseReason.callbackReached;
    }

    // Filet de sécurité si l'environnement utilise un alias de domaine API
    final uri = Uri.tryParse(url);
    if (uri != null && uri.path.startsWith('/payments/paystack/callback')) {
      return PaystackWebViewCloseReason.callbackReached;
    }

    return null;
  }

  void _close(PaystackWebViewCloseReason reason) {
    if (_didClose || !mounted) return;
    _didClose = true;
    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _close(PaystackWebViewCloseReason.cancelledByUser);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        appBar: AppBar(
          backgroundColor: AppColors.white,
          surfaceTintColor: AppColors.white,
          elevation: 0,
          title: Text(
            'Paiement par carte',
            style: AppTypography.font(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.slate900,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close, color: AppColors.black),
            onPressed: () =>
                _close(PaystackWebViewCloseReason.cancelledByUser),
          ),
        ),
        body: Stack(
          children: [
            InAppWebView(
              initialUrlRequest:
                  URLRequest(url: WebUri(widget.authorizationUrl)),
              initialSettings: _settings,
              onProgressChanged: (_, progress) {
                if (!mounted) return;
                setState(() => _progress = progress / 100.0);
              },
              shouldOverrideUrlLoading: (_, navigationAction) async {
                final url = navigationAction.request.url?.toString() ?? '';
                final reason = _classifyInterceptedUrl(url);
                if (reason != null) {
                  _close(reason);
                  return NavigationActionPolicy.CANCEL;
                }
                return NavigationActionPolicy.ALLOW;
              },
              onLoadStart: (_, uri) {
                final url = uri?.toString() ?? '';
                final reason = _classifyInterceptedUrl(url);
                if (reason != null) {
                  _close(reason);
                }
              },
              onUpdateVisitedHistory: (_, uri, __) {
                final url = uri?.toString() ?? '';
                final reason = _classifyInterceptedUrl(url);
                if (reason != null) {
                  _close(reason);
                }
              },
            ),
            if (_progress < 1.0)
              LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                backgroundColor: AppColors.gray100,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                minHeight: 3,
              ),
          ],
        ),
      ),
    );
  }
}
