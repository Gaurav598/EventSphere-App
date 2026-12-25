import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/constants.dart';
import 'package:frontend/features/events/models/event.dart';
import 'package:frontend/features/events/providers/event_provider.dart';
import 'package:frontend/features/tickets/models/ticket.dart';
import 'package:frontend/features/tickets/providers/ticket_provider.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/empty_state_view.dart';
import 'package:frontend/shared/widgets/loading_view.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class EventDetailsScreen extends StatefulWidget {
  final String eventId;
  const EventDetailsScreen({super.key, required this.eventId});

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  Event? _event;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadEvent();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TicketProvider>().refreshSilently();
      }
    });
  }

  Future<void> _loadEvent() async {
    try {
      final provider = context.read<EventProvider>();
      final event = await provider.getEventDetails(widget.eventId);
      if (mounted) {
        setState(() {
          _event = event;
          _isLoading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<String?> _promptForInviteCode() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter Invite Code'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            hintText: 'PRV-XXXXXXXXXX',
            prefixIcon: Icon(Icons.vpn_key_rounded),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return (result == null || result.isEmpty) ? null : result.toUpperCase();
  }

  Future<void> _register() async {
    final event = _event;
    if (event == null) return;
    final eventProvider = context.read<EventProvider>();
    final ticketProvider = context.read<TicketProvider>();
    var inviteCode = eventProvider.inviteCodeFor(widget.eventId);
    if (event.isPrivate && (inviteCode == null || inviteCode.isEmpty)) {
      inviteCode = await _promptForInviteCode();
      if (inviteCode == null || !mounted) return;
      eventProvider.setInviteCode(widget.eventId, inviteCode);
    }
    final success =
        await ticketProvider.register(widget.eventId, inviteCode: inviteCode);
    if (!mounted) return;

    if (success) {
      final status = ticketProvider.lastRegistration?['status'];
      final message = status == 'pending'
          ? 'Registration submitted! Waiting for organizer approval.'
          : status == 'waitlisted'
              ? 'Event is full. You joined the waitlist.'
              : 'Registration confirmed! Opening your QR pass...';
      AnimatedToast.show(context, message: message, isError: false);
      await _loadEvent();
      if (!mounted) return;
      if (status == 'confirmed') {
        final reg = ticketProvider.registrationForEvent(widget.eventId);
        if (reg != null) {
          context.push('/tickets/${reg.id}', extra: reg);
        }
      }
    } else {
      AnimatedToast.show(
        context,
        message: ticketProvider.error ?? 'Registration failed',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(),
        body: const LoadingView(skeleton: false, message: 'Loading experience...'),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event Details')),
        body: EmptyStateView(message: _error!, icon: Icons.error_outline_rounded),
      );
    }

    if (_event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event Details')),
        body: const EmptyStateView(
          message: 'Event not found',
          icon: Icons.event_busy_rounded,
        ),
      );
    }

    final event = _event!;
    final ticketProvider = context.watch<TicketProvider>();
    final myRegistration = ticketProvider.registrationForEvent(widget.eventId);
    final regStatus = myRegistration?.status;
    final isConfirmed = regStatus == 'confirmed' || regStatus == 'checked_in';
    final isPending = regStatus == 'pending';
    final isWaitlisted = regStatus == 'waitlisted';
    final isCancelled = regStatus == 'cancelled';
    final isRejected = regStatus == 'rejected';
    final isFavorite = context.watch<EventProvider>().isFavorite(widget.eventId);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final startFormatted =
        DateFormat('EEEE, MMM d, y • h:mm a').format(event.eventDate.toLocal());
    final endFormatted = event.eventEndDate == null
        ? null
        : DateFormat('EEE, MMM d • h:mm a')
            .format(event.eventEndDate!.toLocal());
    final deadlineFormatted = DateFormat('MMM d, y • h:mm a')
        .format(event.registrationDeadline.toLocal());

    final seatsLeft =
        event.capacity > event.registeredCount ? event.capacity - event.registeredCount : 0;
    final occupancy =
        event.capacity > 0 ? (event.registeredCount / event.capacity).clamp(0.0, 1.0) : 0.0;
    final isFull = seatsLeft == 0;
    final canAct = event.isRegistrationOpen && (!isFull || event.allowWaitlist);
    final gaugeColor = isFull
        ? (event.allowWaitlist ? AppPalette.amber : AppPalette.crimson)
        : occupancy > 0.78
            ? AppPalette.amber
            : AppPalette.emerald;

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: isDark ? 0.85 : 0.94),
              border: Border(
                top: BorderSide(color: theme.colorScheme.outline),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Row(
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            !event.isRegistrationOpen
                                ? 'Closed'
                                : isFull
                                    ? (event.allowWaitlist
                                        ? 'Waitlist Open'
                                        : 'Sold Out')
                                    : '$seatsLeft seats left',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: gaugeColor,
                            ),
                          ),
                          Text(
                            '${event.registeredCount} / ${event.capacity} confirmed',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: isConfirmed && myRegistration != null
                            ? GradientButton(
                                label: regStatus == 'checked_in'
                                    ? 'View Used Pass'
                                    : 'View QR Pass',
                                icon: Icons.qr_code_2_rounded,
                                colors: const [
                                  Color(0xFF10B981),
                                  Color(0xFF0D9488),
                                ],
                                onPressed: () => context.push(
                                  '/tickets/${myRegistration.id}',
                                  extra: myRegistration,
                                ),
                              )
                            : isPending && myRegistration != null
                                ? GradientButton(
                                    label: 'Pending Approval',
                                    icon: Icons.hourglass_top_rounded,
                                    colors: const [
                                      Color(0xFFF59E0B),
                                      Color(0xFFEA580C),
                                    ],
                                    onPressed: () => context.push(
                                      '/tickets/${myRegistration.id}',
                                      extra: myRegistration,
                                    ),
                                  )
                                : isWaitlisted && myRegistration != null
                                    ? GradientButton(
                                        label:
                                            'Waitlisted #${myRegistration.waitlistPosition ?? '—'}',
                                        icon: Icons.queue_rounded,
                                        colors: const [
                                          Color(0xFFF59E0B),
                                          Color(0xFFEA580C),
                                        ],
                                        onPressed: () => context.push(
                                          '/tickets/${myRegistration.id}',
                                          extra: myRegistration,
                                        ),
                                      )
                                    : isRejected
                                        ? const GradientButton(
                                            label: 'Request Rejected',
                                            icon: Icons.block_rounded,
                                            colors: [
                                              Color(0xFF64748B),
                                              Color(0xFF475569),
                                            ],
                                            onPressed: null,
                                          )
                                        : GradientButton(
                                            label: !event.isRegistrationOpen
                                                ? 'Registration Closed'
                                                : !isFull
                                                    ? (event.isPrivate
                                                        ? (isCancelled
                                                            ? 'Request Seat Again'
                                                            : 'Request Invite Seat')
                                                        : (isCancelled
                                                            ? 'Register Again'
                                                            : 'Reserve Your Pass'))
                                                    : (event.allowWaitlist
                                                        ? (isCancelled
                                                            ? 'Join Waitlist Again'
                                                            : 'Join Waitlist')
                                                        : 'Event Full'),
                                            icon: !event.isRegistrationOpen
                                                ? Icons.lock_clock_rounded
                                                : !isFull
                                                    ? Icons
                                                        .confirmation_num_rounded
                                                    : Icons.queue_rounded,
                                            isLoading: ticketProvider.isLoading,
                                            colors: isFull && event.allowWaitlist
                                                ? const [
                                                    Color(0xFFF59E0B),
                                                    Color(0xFFEA580C),
                                                  ]
                                                : null,
                                            onPressed: canAct ? _register : null,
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
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 310,
            pinned: true,
            stretch: true,
            backgroundColor: theme.scaffoldBackgroundColor,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: GlassIconButton(
                icon: Icons.arrow_back_rounded,
                iconColor: Colors.white,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: GlassIconButton(
                  icon: isFavorite
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  tooltip: isFavorite ? 'Remove favorite' : 'Save event',
                  active: isFavorite,
                  iconColor: Colors.white,
                  onPressed: () async {
                    final saved = await context
                        .read<EventProvider>()
                        .toggleFavorite(widget.eventId);
                    if (!context.mounted) return;
                    AnimatedToast.show(
                      context,
                      message: saved
                          ? 'Favorites updated'
                          : 'Could not update favorites',
                      isError: !saved,
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8, right: 12),
                child: GlassIconButton(
                  icon: Icons.calendar_month_rounded,
                  tooltip: 'Add to calendar (.ics)',
                  iconColor: Colors.white,
                  onPressed: () async {
                    final uri = Uri.parse(
                      '${Constants.baseUrl}/events/${widget.eventId}/calendar',
                    );
                    if (!await launchUrl(uri,
                            mode: LaunchMode.externalApplication) &&
                        context.mounted) {
                      AnimatedToast.show(
                        context,
                        message: 'Could not open calendar export',
                        isError: true,
                      );
                    }
                  },
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(
                tag: 'event_image_${event.id}',
                child: Material(
                  color: Colors.transparent,
                  child: EventVisualBanner(
                    category: event.category,
                    height: 310,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 56, 24, 28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                StatusPill(
                                  label: event.category.toUpperCase(),
                                  color: Colors.white,
                                ),
                                if (event.isPrivate)
                                  const StatusPill(
                                    label: 'INVITE ONLY',
                                    color: Color(0xFF0F172A),
                                    icon: Icons.lock_rounded,
                                    solid: true,
                                  ),
                                if (event.allowWaitlist)
                                  const StatusPill(
                                    label: 'WAITLIST ENABLED',
                                    color: AppPalette.mint,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              event.name,
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: Colors.white,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    blurRadius: 16,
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

          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (myRegistration != null) ...[
                        StaggeredEntrance(
                          index: 0,
                          child: _RegistrationStatusBanner(
                            registration: myRegistration,
                            onTap: () => context.push(
                              '/tickets/${myRegistration.id}',
                              extra: myRegistration,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                      // Schedule & Location Bento Card
                      StaggeredEntrance(
                        index: 0,
                        child: GlassCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              _DetailRow(
                                icon: Icons.calendar_today_rounded,
                                accent: AppPalette.violet,
                                title: startFormatted,
                                subtitle: endFormatted != null
                                    ? 'Ends $endFormatted'
                                    : 'Registration deadline: $deadlineFormatted',
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Divider(),
                              ),
                              _DetailRow(
                                icon: Icons.location_on_rounded,
                                accent: AppPalette.mint,
                                title: event.location,
                                subtitle: 'Venue / Access details',
                              ),
                              if (endFormatted != null) ...[
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  child: Divider(),
                                ),
                                _DetailRow(
                                  icon: Icons.timer_outlined,
                                  accent: AppPalette.amber,
                                  title: 'Register before $deadlineFormatted',
                                  subtitle: 'Registration cutoff',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Live Availability Bento Card
                      StaggeredEntrance(
                        index: 1,
                        child: GlassCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'LIVE AVAILABILITY',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.4,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  StatusPill(
                                    label: '${(occupancy * 100).toStringAsFixed(0)}% FILLED',
                                    color: gaugeColor,
                                    showDot: !isFull && event.isRegistrationOpen,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  AnimatedCounter(
                                    value: event.registeredCount,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 6,
                                      bottom: 5,
                                    ),
                                    child: Text(
                                      '/ ${event.capacity} seats reserved',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 800),
                                curve: Curves.easeOutCubic,
                                tween: Tween<double>(begin: 0, end: occupancy),
                                builder: (context, value, _) {
                                  return Container(
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme
                                          .surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: value.clamp(0.0, 1.0),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          gradient: LinearGradient(
                                            colors: [
                                              gaugeColor,
                                              AppPalette.violet,
                                            ],
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: gaugeColor.withValues(
                                                alpha: 0.45,
                                              ),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // About Section
                      StaggeredEntrance(
                        index: 2,
                        child: GlassCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'About this Experience',
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                event.description,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  height: 1.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Entry Guidelines Card
                      StaggeredEntrance(
                        index: 3,
                        child: GlassCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pass & Entry Guidelines',
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 14),
                              _GuidelineRow(
                                'Signed digital passes are issued per attendee and verified online at check-in.',
                              ),
                              _GuidelineRow(
                                'Bring a valid photo ID matching the attendee profile name.',
                              ),
                              _GuidelineRow(
                                'Cancelling a confirmed seat automatically promotes the next waitlisted guest.',
                              ),
                              _GuidelineRow(
                                'Organizers reserve the right to update schedule details when necessary.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;

  const _DetailRow({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.3)),
          ),
          child: Icon(icon, color: accent, size: 21),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _GuidelineRow extends StatelessWidget {
  final String text;
  const _GuidelineRow(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 7),
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppPalette.mint,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _RegistrationStatusBanner extends StatelessWidget {
  final Ticket registration;
  final VoidCallback onTap;

  const _RegistrationStatusBanner({
    required this.registration,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = registration.status;
    final color = AppPalette.statusColor(status);
    final (icon, title, subtitle) = switch (status) {
      'confirmed' => (
          Icons.verified_rounded,
          'You’re Registered',
          registration.ticketStatus == 'READY'
              ? 'Your signed QR pass is ready. Tap to open.'
              : 'Approved! Your QR pass is being prepared.',
        ),
      'checked_in' => (
          Icons.check_circle_rounded,
          'Checked In',
          'Your pass has already been verified at entry.',
        ),
      'pending' => (
          Icons.hourglass_top_rounded,
          'Awaiting Organizer Approval',
          'You are already registered for this private event. Your QR pass and dashboard listing unlock once approved.',
        ),
      'waitlisted' => (
          Icons.queue_rounded,
          'On Waitlist (#${registration.waitlistPosition ?? '—'})',
          'You will be automatically promoted and issued a pass if a seat opens.',
        ),
      'rejected' => (
          Icons.cancel_outlined,
          'Request Rejected',
          'The organizer did not approve this request. No ticket was issued.',
        ),
      _ => (
          Icons.block_rounded,
          'Previous Registration Cancelled',
          'Any previously issued or screenshot QR pass is invalid. You can register again below.',
        ),
    };

    return TactileScale(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderRadius: 20,
        border: Border.all(color: color.withValues(alpha: 0.45)),
        color: color.withValues(alpha: 0.1),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(color: color),
                  ),
                  const SizedBox(height: 3),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: color),
          ],
        ),
      ),
    );
  }
}
