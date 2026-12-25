import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:frontend/features/tickets/models/ticket.dart';
import 'package:frontend/features/tickets/providers/ticket_provider.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/loading_view.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class TicketDetailsScreen extends StatefulWidget {
  final Ticket ticket;

  const TicketDetailsScreen({super.key, required this.ticket});

  @override
  State<TicketDetailsScreen> createState() => _TicketDetailsScreenState();
}

class _TicketDetailsScreenState extends State<TicketDetailsScreen> {
  Ticket? _ticket;
  String? _error;
  bool _isOffline = false;
  bool _isRevoked = false;
  DateTime? _loadedRegisteredAt;
  Timer? _pollTimer;
  int _pollAttempts = 0;

  @override
  void initState() {
    super.initState();
    _loadedRegisteredAt = widget.ticket.registeredAt;
    _ticket = widget.ticket.canDisplayTicket ? widget.ticket : null;
    if (const {'confirmed', 'checked_in'}.contains(widget.ticket.status)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    if (_pollAttempts >= 8) return;
    _pollAttempts++;
    _pollTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && _ticket == null && !_isRevoked) {
        _load(silent: true);
      }
    });
  }

  Future<void> _load({bool silent = false}) async {
    final provider = context.read<TicketProvider>();
    final latest = provider.registrationForEvent(widget.ticket.eventId) ?? widget.ticket;
    if (!const {'confirmed', 'checked_in'}.contains(latest.status)) {
      _pollTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _ticket = null;
        _isRevoked = latest.status == 'cancelled' || latest.status == 'rejected';
        _error = null;
      });
      return;
    }

    final result = await provider.loadIssuedTicket(latest);
    if (!mounted) return;
    final code = provider.lastErrorCode;
    final revoked = result == null &&
        code != null &&
        code != 'TICKET_NOT_READY' &&
        code != 'TICKET_FAILED';
    setState(() {
      _ticket = result;
      _isRevoked = revoked;
      _error = result == null ? provider.error : null;
      _isOffline = result != null &&
          (provider.error?.startsWith('Showing a downloaded ticket offline') ??
              false);
    });
    if (result != null) {
      _pollTimer?.cancel();
    } else if (!revoked && (code == 'TICKET_NOT_READY' || code == null)) {
      _schedulePoll();
    } else {
      _pollTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TicketProvider>();
    final liveReg = provider.registrationForEvent(widget.ticket.eventId);
    final effectiveReg = liveReg ?? widget.ticket;

    // Live transition: if admin approves a pending request OR user re-registered
    // and got re-confirmed while viewing this screen, reset revoked flag and load new QR.
    final reRegistered = _loadedRegisteredAt != null &&
        effectiveReg.registeredAt.isAfter(_loadedRegisteredAt!);
    if (reRegistered && effectiveReg.status == 'confirmed') {
      _loadedRegisteredAt = effectiveReg.registeredAt;
      _isRevoked = false;
      _error = null;
      _ticket = null;
      _pollAttempts = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    } else if (effectiveReg.status == 'confirmed' &&
        _ticket == null &&
        !_isRevoked &&
        !provider.isLoading &&
        _pollTimer == null &&
        _error == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }

    // Live revocation: if admin removes/cancels the user while QR is open, hide QR immediately.
    if (!const {'confirmed', 'checked_in'}.contains(effectiveReg.status)) {
      return _registrationDetails(context, effectiveReg);
    }
    if (_isRevoked) {
      return _registrationDetails(
        context,
        Ticket(
          id: effectiveReg.id,
          eventId: effectiveReg.eventId,
          userId: effectiveReg.userId,
          status: 'cancelled',
          ticketStatus: 'NOT_REQUIRED',
          registeredAt: effectiveReg.registeredAt,
          event: effectiveReg.event,
        ),
      );
    }
    if (provider.isLoading && _ticket == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event Pass')),
        body: const LoadingView(skeleton: false, message: 'Verifying your pass...'),
      );
    }
    if (_ticket == null || _ticket!.qrPayload == null) {
      return _pendingPassView(context, effectiveReg);
    }

    final ticket = _ticket!;
    final theme = Theme.of(context);
    final statusColor = AppPalette.statusColor(ticket.status);
    final eventDate = ticket.event?.eventDate.toLocal();

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Digital Event Pass'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh pass',
              onPressed: _load,
            ),
          ),
        ],
      ),
      body: AmbientMeshBackground(
        intensity: 0.85,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: StaggeredEntrance(
                  child: Semantics(
                    label: 'QR event ticket for ${ticket.event?.name ?? 'event'}',
                    child: ClipPath(
                      clipper: const TicketNotchClipper(
                        notchRadius: 15,
                        notchPositionFraction: 0.33,
                        cornerRadius: 28,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          boxShadow: [
                            BoxShadow(
                              color: AppPalette.violet.withValues(alpha: 0.22),
                              blurRadius: 40,
                              offset: const Offset(0, 18),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Holographic Boarding-Pass Header
                            HolographicSheen(
                              child: EventVisualBanner(
                                category: ticket.event?.category ?? 'conference',
                                height: 196,
                                child: Padding(
                                  padding: const EdgeInsets.all(22),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'EVENTSPHERE PASS',
                                            style: GoogleFonts.spaceGrotesk(
                                              color: Colors.white
                                                  .withValues(alpha: 0.85),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.8,
                                            ),
                                          ),
                                          StatusPill(
                                            label: ticket.status
                                                .replaceAll('_', ' ')
                                                .toUpperCase(),
                                            color: statusColor,
                                            showDot: true,
                                            solid: true,
                                          ),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            ticket.event?.name ?? 'Event Pass',
                                            style: theme
                                                .textTheme.headlineMedium
                                                ?.copyWith(color: Colors.white),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (eventDate != null ||
                                              ticket.event?.location != null) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              [
                                                if (eventDate != null)
                                                  DateFormat('EEE, MMM d • h:mm a')
                                                      .format(eventDate),
                                                if (ticket.event?.location != null)
                                                  ticket.event!.location,
                                              ].join(' • '),
                                              style: GoogleFonts.plusJakartaSans(
                                                color: Colors.white
                                                    .withValues(alpha: 0.85),
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Perforated Tear-Line
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              child: DashedDivider(),
                            ),

                            // QR Body
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 4, 24, 26),
                              child: Column(
                                children: [
                                  if (_isOffline) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      margin: const EdgeInsets.only(bottom: 18),
                                      decoration: BoxDecoration(
                                        color: AppPalette.amber
                                            .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: AppPalette.amber
                                              .withValues(alpha: 0.45),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.wifi_off_rounded,
                                            size: 18,
                                            color: AppPalette.amber,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'Offline copy — entry remains subject to online server validation.',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: AppPalette.amber,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.12),
                                          blurRadius: 20,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: QrImageView(
                                      data: ticket.qrPayload!,
                                      version: QrVersions.auto,
                                      size: 224,
                                      eyeStyle: const QrEyeStyle(
                                        eyeShape: QrEyeShape.square,
                                        color: Color(0xFF0A0D18),
                                      ),
                                      dataModuleStyle: const QrDataModuleStyle(
                                        dataModuleShape:
                                            QrDataModuleShape.square,
                                        color: Color(0xFF0A0D18),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    'Present this cryptographically signed QR code at the venue entrance.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 14),
                                  TactileScale(
                                    onTap: () {
                                      Clipboard.setData(
                                        ClipboardData(text: ticket.id),
                                      );
                                      AnimatedToast.show(
                                        context,
                                        message: 'Registration ID copied',
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme
                                            .colorScheme.surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'ID: ${ticket.id}',
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(
                                            Icons.copy_rounded,
                                            size: 14,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pendingPassView(BuildContext context, Ticket registration) {
    final theme = Theme.of(context);
    final statusColor = AppPalette.statusColor(registration.ticketStatus);
    final canRetry = registration.ticketStatus == 'FAILED' ||
        registration.ticketStatus == 'RETRYABLE';

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Event Pass')),
      body: AmbientMeshBackground(
        intensity: 0.55,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: StaggeredEntrance(
                  child: GlassCard(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: statusColor.withValues(alpha: 0.14),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Icon(
                            Icons.qr_code_2_rounded,
                            size: 36,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(height: 18),
                        StatusPill(
                          label: 'PASS ${registration.ticketStatus}',
                          color: statusColor,
                          showDot: !canRetry,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          registration.event?.name ?? 'Preparing your pass',
                          style: theme.textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _error ??
                              'Your signed QR pass is being generated in the background.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: GradientButton(
                            label: 'Refresh Pass',
                            icon: Icons.refresh_rounded,
                            height: 48,
                            onPressed: _load,
                          ),
                        ),
                        if (canRetry) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.replay_rounded),
                              label: const Text('Retry Ticket Generation'),
                              onPressed: () async {
                                await context
                                    .read<TicketProvider>()
                                    .retryTicket(registration.id);
                                if (mounted) {
                                  _pollAttempts = 0;
                                  await _load();
                                }
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _registrationDetails(BuildContext context, Ticket registration) {
    final theme = Theme.of(context);
    final color = AppPalette.statusColor(registration.status);
    final icon = switch (registration.status) {
      'pending' => Icons.hourglass_top_rounded,
      'waitlisted' => Icons.queue_rounded,
      'rejected' => Icons.cancel_outlined,
      _ => Icons.event_busy_rounded,
    };

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Registration Status')),
      body: AmbientMeshBackground(
        intensity: 0.55,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: StaggeredEntrance(
                  child: GlassCard(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withValues(alpha: 0.14),
                            border:
                                Border.all(color: color.withValues(alpha: 0.4)),
                          ),
                          child: Icon(icon, size: 36, color: color),
                        ),
                        const SizedBox(height: 20),
                        StatusPill(
                          label: registration.status
                              .replaceAll('_', ' ')
                              .toUpperCase(),
                          color: color,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          registration.event?.name ?? 'Event Registration',
                          style: theme.textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        if (registration.status == 'pending')
                          Text(
                            'Your private invite request is awaiting organizer approval.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        if (registration.status == 'waitlisted')
                          Text(
                            'You are currently #${registration.waitlistPosition ?? '—'} on the waitlist. You will be automatically promoted if a seat opens.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        if (registration.status == 'rejected')
                          Text(
                            'The organizer did not approve this request.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        if (registration.status == 'cancelled')
                          Text(
                            'This registration has been cancelled or removed by the organizer. Any previously issued or screenshot QR code is invalid and will be rejected at check-in.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        if (registration.canCancel) ...[
                          const SizedBox(height: 26),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppPalette.crimson,
                                side: BorderSide(
                                  color: AppPalette.crimson.withValues(alpha: 0.5),
                                ),
                              ),
                              icon: const Icon(Icons.event_busy_rounded),
                              label: const Text('Cancel Registration'),
                              onPressed: () async {
                                final success = await context
                                    .read<TicketProvider>()
                                    .cancel(registration.id);
                                if (success && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
