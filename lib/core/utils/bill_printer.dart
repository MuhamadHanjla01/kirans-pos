import '../models/pos_models.dart';
import '../widgets/upi_qr_card.dart';
import 'bill_printer_stub.dart'
    if (dart.library.js_interop) 'bill_printer_web.dart';
import 'currency_formatter.dart';

/// Opens the printable thermal-style receipt dialog on Web.
Future<bool> printBillReceipt(BillReceipt receipt) {
  return printPlatformBillReceipt(receipt);
}

String _normalizeWhatsappPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 10) return '';
  return digits.length == 10 ? '91$digits' : digits;
}

String _formatDateTime(DateTime dt) {
  final dateStr =
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
  final timeStr =
      '$hour12:${dt.minute.toString().padLeft(2, '0')} ${dt.hour >= 12 ? 'PM' : 'AM'}';
  return '$dateStr · $timeStr';
}

/// Builds a formatted WhatsApp bill message and opens `wa.me/<phone>?text=...`.
Future<bool> shareBillOnWhatsApp(BillReceipt receipt) {
  final normalizedPhone = _normalizeWhatsappPhone(receipt.customerWhatsapp ?? '');
  if (normalizedPhone.isEmpty) return Future<bool>.value(false);

  final msg = StringBuffer()
    ..writeln('*${receipt.storeName}*')
    ..writeln(receipt.storeAddress)
    ..writeln('Tel: ${receipt.storePhone}')
    ..writeln('---------------------------')
    ..writeln('Bill No: *${receipt.billNumber}*')
    ..writeln('Date: ${_formatDateTime(receipt.issuedAt)}')
    ..writeln('Payment: ${receipt.paymentMethod.label}');
  if (receipt.customerName != null) {
    msg.writeln('Customer: ${receipt.customerName}');
  }
  msg.writeln('---------------------------');
  for (final item in receipt.items) {
    msg.writeln(
      '${item.product.name} × ${item.quantity} = ${CurrencyFormatter.inr(item.lineTotal, decimals: 2)}',
    );
  }
  msg
    ..writeln('---------------------------')
    ..writeln(
      '*GRAND TOTAL: ${CurrencyFormatter.inr(receipt.grandTotal, decimals: 2)}*',
    );
  if (receipt.isSplitKhata) {
    final modeLabel = receipt.paidNowMethod?.label ?? 'Cash';
    msg
      ..writeln(
        'Paid Now ($modeLabel): ${CurrencyFormatter.inr(receipt.paidNow ?? 0, decimals: 2)}',
      )
      ..writeln(
        '*Added to Khata Due: ${CurrencyFormatter.inr(receipt.khataDueAdded ?? 0, decimals: 2)}*',
      );
  } else if (receipt.cashReceived != null) {
    msg.writeln(
      'Cash: ${CurrencyFormatter.inr(receipt.cashReceived!, decimals: 2)} | Change: ${CurrencyFormatter.inr(receipt.changeAmount ?? 0, decimals: 2)}',
    );
  }
  msg
    ..writeln('UPI: ${receipt.upiId}')
    ..writeln('Thank you! Visit again.');

  final url =
      'https://wa.me/$normalizedPhone?text=${Uri.encodeComponent(msg.toString())}';
  return openPlatformExternalUrl(url);
}

/// Shares a customer's full Khata statement (date-wise items & payments) on WhatsApp.
Future<bool> shareKhataLedgerOnWhatsApp({
  required String storeName,
  required String upiId,
  required KhataAccount account,
  KhataEntry? singleEntry,
}) {
  final normalizedPhone = _normalizeWhatsappPhone(account.phone);
  if (normalizedPhone.isEmpty) return Future<bool>.value(false);

  final entries = singleEntry != null ? [singleEntry] : account.entries;
  final msg = StringBuffer()
    ..writeln('*$storeName — Khata Statement*')
    ..writeln('Customer: *${account.name}*')
    ..writeln('Phone: ${account.phone}')
    ..writeln('---------------------------');

  if (entries.isEmpty) {
    msg.writeln('No transactions recorded yet.');
  } else {
    for (final entry in entries.take(15)) {
      msg.writeln('Date: ${_formatDateTime(entry.dateTime)}');
      if (entry.type == KhataEntryType.sale) {
        if (entry.billNumber != null) {
          msg.writeln('Bill: ${entry.billNumber}');
        }
        for (final item in entry.items) {
          msg.writeln(
            '• ${item.name} × ${item.quantity} = ${CurrencyFormatter.inr(item.lineTotal, decimals: 2)}',
          );
        }
        msg.writeln(
          'Total: ${CurrencyFormatter.inr(entry.billTotal, decimals: 2)}',
        );
        if (entry.paidNow > 0) {
          msg.writeln(
            'Paid Now (${entry.paidMode?.label ?? "Cash"}): ${CurrencyFormatter.inr(entry.paidNow, decimals: 2)}',
          );
        }
        msg.writeln(
          'Due Added: ${CurrencyFormatter.inr(entry.dueDelta, decimals: 2)}',
        );
      } else {
        msg.writeln(
          'Payment Received (${entry.paidMode?.label ?? "UPI"}): ${CurrencyFormatter.inr(entry.paidNow, decimals: 2)}',
        );
      }
      msg.writeln('---------------------------');
    }
  }

  msg.writeln(
    '*TOTAL PENDING DUE: ${CurrencyFormatter.inr(account.dueAmount, decimals: 2)}*',
  );
  if (account.dueAmount > 0 && upiId.trim().isNotEmpty) {
    final upiUri = buildUpiPaymentUri(
      upiId: upiId,
      payeeName: storeName,
      amount: account.dueAmount,
      note: 'Khata Payment - ${account.name}',
    );
    final qrImageUrl =
        'https://api.qrserver.com/v1/create-qr-code/?size=300x300&data=${Uri.encodeComponent(upiUri)}';
    msg
      ..writeln('Pay via UPI ID: $upiId')
      ..writeln('Tap to Pay (UPI): $upiUri')
      ..writeln('Dynamic UPI QR: $qrImageUrl');
  } else {
    msg.writeln('Pay via UPI: $upiId');
  }
  msg.writeln('Thank you!');

  final url =
      'https://wa.me/$normalizedPhone?text=${Uri.encodeComponent(msg.toString())}';
  return openPlatformExternalUrl(url);
}
