import '../../../models/course_draft.dart';
import '../../../models/transport.dart';

/// transport-selection.ts appliedTransport — a saved lookup applies only to
/// the same date, direction, origin and mode; manual time edits win.
AppliedTransport? appliedTransport(
  CourseDraft d,
  TransportDirection direction,
  String today,
) {
  final inbound = direction == TransportDirection.inbound;
  final x = inbound ? d.inboundTransport : d.outboundTransport;
  final date = (inbound ? d.startDate : (d.endDate ?? d.startDate)) ?? today;
  final origin = inbound ? d.origin : (d.originEnd ?? d.origin);
  if (x == null ||
      x.direction != direction ||
      x.date != date ||
      x.origin != origin ||
      x.mode != (d.wide == WideMode.air ? 'air' : 'ship') ||
      (d.wide == WideMode.own && d.resident == true)) {
    return null;
  }
  // Manual time edits take precedence. Air arrivals carry their own time.
  if ((!inbound || x.mode == 'ship') &&
      x.time != (inbound ? d.depTime : d.retTime)) {
    return null;
  }
  return x;
}

/// save-draft.ts prepareSavedDraft — freeze implicit today before saving or
/// leaving the page to sign in.
CourseDraft prepareSavedDraft(
  CourseDraft draft,
  List<String> dates,
  String fallbackName,
) => draft.copyWith(
  name: draft.name.trim().isEmpty ? fallbackName : draft.name.trim(),
  startDate: dates.first,
  endDate: dates.last,
);
