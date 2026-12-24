import 'package:flutter/material.dart';

import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../core/utils/friendly_error.dart';
import '../../data/models/service_request.dart';
import '../../data/repositories/request_repository.dart';
import '../maps/live_tracking_service.dart';

/// One step forward in the provider's workflow (accepted → on the way → ...).
class NextStep {
  final String label;
  final IconData icon;
  final RequestStatus next;
  const NextStep(this.label, this.icon, this.next);
}

class RequestActions {
  RequestActions._();

  static final RequestRepository _repo = RequestRepository();

  static NextStep? nextStep(RequestStatus current) {
    switch (current) {
      case RequestStatus.accepted:
        return const NextStep('أنا في الطريق', Icons.directions_car_rounded,
            RequestStatus.onTheWay);
      case RequestStatus.onTheWay:
        return const NextStep(
            'وصلت للموقع', Icons.place_rounded, RequestStatus.arrived);
      case RequestStatus.arrived:
        return const NextStep(
            'تم إنجاز الخدمة', Icons.verified_rounded, RequestStatus.completed);
      default:
        return null;
    }
  }

  /// Moves the request to its next status and starts/stops the live location
  /// sharing accordingly. Returns true when the status changed.
  static Future<bool> advance(BuildContext context, ServiceRequest r) async {
    final step = nextStep(r.effectiveStatus);
    if (step == null) return false;
    final messenger = context;
    try {
      await _repo.updateStatus(r.id, step.next);
    } catch (e) {
      if (messenger.mounted)
        showAppSnack(messenger, friendlyError(e), error: true);
      return false;
    }
    Haptic.success();

    String? warning;
    switch (step.next) {
      case RequestStatus.onTheWay:
        warning = await LiveTrackingService.instance.start(r.id);
        break;
      case RequestStatus.arrived:
        await LiveTrackingService.instance.stop(clear: false);
        break;
      case RequestStatus.completed:
        await LiveTrackingService.instance.stop(clear: false);
        await _repo.clearProviderLocation(r.id);
        break;
      default:
        break;
    }

    if (messenger.mounted) {
      if (step.next == RequestStatus.completed) Confetti.burst(messenger);
      if (warning != null) showAppSnack(messenger, warning, error: true);
    }
    return true;
  }
}
