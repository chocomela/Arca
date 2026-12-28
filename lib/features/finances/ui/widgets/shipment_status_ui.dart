import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';

String shipmentStatusLabel(String status, AppLocalizations l10n) {
  switch (status) {
    case 'pending':
      return l10n.shipments_statusPending;
    case 'picked_up':
      return l10n.shipments_statusPickedUp;
    case 'in_transit':
      return l10n.shipments_statusInTransit;
    case 'delivered':
      return l10n.shipments_statusDelivered;
    case 'failed':
      return l10n.shipments_statusFailed;
    case 'returned':
      return l10n.shipments_statusReturned;
    default:
      return status;
  }
}

Color shipmentStatusColor(String status, ColorScheme scheme) {
  switch (status) {
    case 'pending':
      return Colors.amber.shade700;
    case 'picked_up':
      return Colors.orange.shade700;
    case 'in_transit':
      return Colors.blue.shade700;
    case 'delivered':
      return Colors.green.shade700;
    case 'failed':
      return scheme.error;
    case 'returned':
      return Colors.brown.shade600;
    default:
      return scheme.outline;
  }
}

String shipmentShortDate(DateTime date) {
  final local = date.toLocal();
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  return '$dd/$mm/${local.year}';
}

String shipmentDateWithTime(DateTime date) {
  final local = date.toLocal();
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$dd/$mm/${local.year} $hh:$min';
}
