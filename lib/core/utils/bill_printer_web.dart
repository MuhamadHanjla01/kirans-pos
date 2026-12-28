import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../models/pos_models.dart';
import 'currency_formatter.dart';

Future<bool> printPlatformBillReceipt(BillReceipt receipt) async {
  try {
    final rowsHtml = StringBuffer();
    for (final item in receipt.items) {
      final name = _esc(item.product.name);
      final rate = CurrencyFormatter.inr(item.product.price, decimals: 2);
      final lineTotal = CurrencyFormatter.inr(item.lineTotal, decimals: 2);
      rowsHtml.writeln('''
        <tr>
          <td class="item">$name</td>
          <td class="num">${item.quantity}</td>
          <td class="num">$rate</td>
          <td class="num">$lineTotal</td>
        </tr>
      ''');
    }

    final dt = receipt.issuedAt;
    final dateStr =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final timeStr =
        '$hour12:${dt.minute.toString().padLeft(2, '0')} ${dt.hour >= 12 ? 'PM' : 'AM'}';

    final gstRow = receipt.gstAmount > 0
        ? '<div class="row"><span>GST (5%)</span><span>${CurrencyFormatter.inr(receipt.gstAmount, decimals: 2)}</span></div>'
        : '';
    final cashRow = receipt.isSplitKhata
        ? '<div class="row"><span>Paid Now (${_esc(receipt.paidNowMethod?.label ?? "Cash")})</span><span>${CurrencyFormatter.inr(receipt.paidNow ?? 0, decimals: 2)}</span></div>'
            '<div class="row total"><span>KHATA DUE ADDED</span><span>${CurrencyFormatter.inr(receipt.khataDueAdded ?? 0, decimals: 2)}</span></div>'
        : receipt.cashReceived != null
            ? '<div class="row"><span>Cash Received</span><span>${CurrencyFormatter.inr(receipt.cashReceived!, decimals: 2)}</span></div>'
                '<div class="row"><span>Change</span><span>${CurrencyFormatter.inr(receipt.changeAmount ?? 0, decimals: 2)}</span></div>'
            : '';
    final customerRow = receipt.customerName != null
        ? '<div>Customer: ${_esc(receipt.customerName!)}</div>'
        : '';

    final html = '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<title>Bill ${_esc(receipt.billNumber)}</title>
<style>
  @page { size: 80mm auto; margin: 4mm; }
  body { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; width: 72mm; margin: 0 auto; color: #111; font-size: 12px; }
  .center { text-align: center; }
  h2 { margin: 0 0 2px; font-size: 16px; }
  .muted { color: #555; font-size: 11px; }
  .sep { border-top: 1px dashed #333; margin: 8px 0; }
  table { width: 100%; border-collapse: collapse; }
  th { text-align: left; font-size: 11px; border-bottom: 1px dashed #333; padding-bottom: 4px; }
  th.num, td.num { text-align: right; white-space: nowrap; }
  td { padding: 4px 0; vertical-align: top; }
  td.item { padding-right: 4px; }
  .row { display: flex; justify-content: space-between; margin: 3px 0; }
  .total { font-weight: 800; font-size: 14px; margin-top: 4px; }
</style>
</head>
<body>
  <div class="center">
    <h2>${_esc(receipt.storeName)}</h2>
    <div class="muted">${_esc(receipt.storeAddress)}</div>
    <div class="muted">${_esc(receipt.storePhone)}</div>
  </div>
  <div class="sep"></div>
  <div>Bill: <strong>${_esc(receipt.billNumber)}</strong></div>
  <div>Date: $dateStr · $timeStr</div>
  <div>Payment: ${_esc(receipt.paymentMethod.label)}</div>
  $customerRow
  <div class="sep"></div>
  <table>
    <thead>
      <tr><th>Item</th><th class="num">Qty</th><th class="num">Rate</th><th class="num">Amt</th></tr>
    </thead>
    <tbody>$rowsHtml</tbody>
  </table>
  <div class="sep"></div>
  <div class="row"><span>Subtotal</span><span>${CurrencyFormatter.inr(receipt.subtotal, decimals: 2)}</span></div>
  $gstRow
  <div class="row total"><span>GRAND TOTAL</span><span>${CurrencyFormatter.inr(receipt.grandTotal, decimals: 2)}</span></div>
  $cashRow
  <div class="sep"></div>
  <div class="center muted">UPI: ${_esc(receipt.upiId)}</div>
  <div class="center" style="margin-top:6px;">Thank you! Visit again.</div>
</body>
</html>
''';

    // Hidden iframe prints cleanly even on mobile browsers without popup blockers
    final iframe = web.HTMLIFrameElement()
      ..style.position = 'fixed'
      ..style.right = '0'
      ..style.bottom = '0'
      ..style.width = '0'
      ..style.height = '0'
      ..style.border = '0';

    web.document.body?.appendChild(iframe);
    final doc = iframe.contentDocument;
    if (doc == null) {
      iframe.remove();
      return false;
    }

    doc.open();
    doc.write(html.toJS);
    doc.close();

    iframe.contentWindow?.focus();
    iframe.contentWindow?.print();

    Future<void>.delayed(const Duration(seconds: 2), () => iframe.remove());
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> openPlatformExternalUrl(String url) async {
  try {
    web.window.open(url, '_blank');
    return true;
  } catch (_) {
    return false;
  }
}

String _esc(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}
