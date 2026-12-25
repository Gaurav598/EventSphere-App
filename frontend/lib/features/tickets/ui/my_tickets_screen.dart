import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/constants.dart';
import 'package:frontend/features/tickets/models/ticket.dart';
import 'package:frontend/features/tickets/providers/ticket_provider.dart';
import 'package:frontend/shared/widgets/animated_confirm_dialog.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/empty_state_view.dart';
import 'package:frontend/shared/widgets/error_view.dart';
import 'package:frontend/shared/widgets/loading_view.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class MyTicketsScreen extends StatefulWidget {
  const MyTicketsScreen({super.key});

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TicketProvider>().fetchMyTickets();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _cancel(Ticket ticket) async {
    final isRequest = ticket.status == 'pending' || ticket.status == 'waitlisted';
    final confirmed = await AnimatedConfirmDialog.show(
      context,
      title: isRequest ? 'Cancel Request' : 'Cancel Registration',
      message: isRequest
          ? 'Remove your ${ticket.status} spot for ${ticket.event?.name ?? 'this event'}?'
          : 'Release your spot for ${ticket.event?.name ?? 'this event'}? Any issued QR pass will become invalid immediately.',
      icon: Icons.event_busy_rounded,
      color: AppPalette.crimson,
      confirmText: isRequest ? 'Cancel Request' : 'Cancel Spot',
    );
    if (!confirmed || !mounted) return;
    final provider = context.read<TicketProvider>();
    final success = await provider.cancel(ticket.id);
    if (!mounted) return;
    AnimatedToast.show(
      context,
      message: success
          ? (isRequest ? 'Request cancelled' : 'Registration cancelled')
          : provider.error ?? 'Cancellation failed',
      isError: !success,
    );
  }

  Future<void> _exportCalendar(String eventId) async {
    final uri = Uri.parse('${Constants.baseUrl}/events/$eventId/calendar');
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      AnimatedToast.show(
        context,
        message: 'Could not open calendar export',
        isError: true,
      );
    }
  }

  String _countdownLabel(DateTime? eventDate) {
    if (eventDate == null) return 'UPCOMING';
    final now = DateTime.now();
    final diff = eventDate.toLocal().difference(now);
    if (diff.isNegative) return 'LIVE / STARTED';
    if (diff.inHours < 1) return 'IN ${diff.inMinutes.clamp(1, 59)}M';
    if (diff.inHours < 24) return 'IN ${diff.inHours}H';
    if (diff.inDays == 1) return 'TOMORROW';
    return 'IN ${diff.inDays} DAYS';
  }

  bool _matchesQuery(Ticket ticket, String query) {
    if (query.isEmpty) return true;
    final haystack = [
      ticket.event?.name ?? '',
      ticket.event?.location ?? '',
      ticket.event?.category ?? '',
      ticket.status,
    ].join(' ').toLowerCase();
    return haystack.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TicketProvider>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final query = _searchController.text.trim().toLowerCase();

    final allTickets = provider.myTickets;
    final activePasses = allTickets
        .where((t) => t.status == 'confirmed' && _matchesQuery(t, query))
        .toList()
      ..sort((a, b) {
        final ad = a.event?.eventDate ?? a.registeredAt;
        final bd = b.event?.eventDate ?? b.registeredAt;
        return ad.compareTo(bd);
      });
    final requests = allTickets
        .where(
          (t) =>
              (t.status == 'pending' || t.status == 'waitlisted') &&
              _matchesQuery(t, query),
        )
        .toList();
    final history = allTickets
        .where(
          (t) =>
              (t.status == 'checked_in' ||
                  t.status == 'cancelled' ||
                  t.status == 'rejected') &&
              _matchesQuery(t, query),
        )
        .toList();

    final totalActive = allTickets.where((t) => t.status == 'confirmed').length;
    final totalRequests = allTickets
        .where((t) => t.status == 'pending' || t.status == 'waitlisted')
        .length;
    final totalHistory = allTickets
        .where(
          (t) =>
              t.status == 'checked_in' ||
              t.status == 'cancelled' ||
              t.status == 'rejected',
        )
        .length;

    final nextUpPass = query.isEmpty && activePasses.isNotEmpty
        ? activePasses.first
        : null;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('Pass Wallet'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GlassIconButton(
                icon: Icons.refresh_rounded,
                tooltip: 'Refresh wallet',
                onPressed: provider.fetchMyTickets,
              ),
            ),
          ],
        ),
        body: AmbientMeshBackground(
          intensity: 0.48,
          child: SafeArea(
            child: provider.isLoading && allTickets.isEmpty
                ? const LoadingView()
                : provider.error != null && allTickets.isEmpty
                    ? ErrorView(
                        message: provider.error!,
                        onRetry: provider.fetchMyTickets,
                      )
                    : allTickets.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const EmptyStateView(
                                    message:
                                        'Your Pass Wallet is empty. Reserve a seat to get an instant signed QR pass.',
                                    icon: Icons.confirmation_num_outlined,
                                  ),
                                  const SizedBox(height: 16),
                                  GradientButton(
                                    label: 'Explore Events',
                                    icon: Icons.explore_rounded,
                                    height: 48,
                                    onPressed: () => context.go('/events'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 780),
                              child: Column(
                                children: [
                                  // Summary KPI Row
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      18,
                                      8,
                                      18,
                                      12,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _WalletStatChip(
                                            label: 'ACTIVE',
                                            count: totalActive,
                                            color: AppPalette.emerald,
                                            icon: Icons.qr_code_2_rounded,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: _WalletStatChip(
                                            label: 'PENDING',
                                            count: totalRequests,
                                            color: AppPalette.amber,
                                            icon: Icons.hourglass_top_rounded,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: _WalletStatChip(
                                            label: 'HISTORY',
                                            count: totalHistory,
                                            color: AppPalette.violet,
                                            icon: Icons.history_rounded,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Search Bar (shown when wallet has 3+ items)
                                  if (allTickets.length >= 3)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        18,
                                        0,
                                        18,
                                        12,
                                      ),
                                      child: TextField(
                                        controller: _searchController,
                                        decoration: InputDecoration(
                                          hintText:
                                              'Search passes, venues, status...',
                                          prefixIcon:
                                              const Icon(Icons.search_rounded),
                                          suffixIcon: _searchController
                                                  .text.isNotEmpty
                                              ? IconButton(
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                  ),
                                                  onPressed: () {
                                                    _searchController.clear();
                                                    setState(() {});
                                                  },
                                                )
                                              : null,
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),

                                  // Segmented Tabs
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      18,
                                      0,
                                      18,
                                      12,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.05)
                                            : const Color(0xFFE9ECF5),
                                        borderRadius: BorderRadius.circular(15),
                                        border: Border.all(
                                          color: theme.colorScheme.outline,
                                        ),
                                      ),
                                      child: TabBar(
                                        indicator: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                          gradient: const LinearGradient(
                                            colors: [
                                              AppPalette.violet,
                                              AppPalette.violetDeep,
                                            ],
                                          ),
                                        ),
                                        tabs: [
                                          Tab(
                                            height: 38,
                                            text:
                                                'Passes (${activePasses.length})',
                                          ),
                                          Tab(
                                            height: 38,
                                            text:
                                                'Requests (${requests.length})',
                                          ),
                                          Tab(
                                            height: 38,
                                            text:
                                                'History (${history.length})',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  Expanded(
                                    child: TabBarView(
                                      children: [
                                        _buildActiveTab(
                                          context,
                                          provider,
                                          activePasses,
                                          nextUpPass,
                                        ),
                                        _buildListTab(
                                          context,
                                          provider,
                                          requests,
                                          emptyMessage:
                                              'No pending private invites or waitlist spots.',
                                          emptyIcon: Icons.inbox_rounded,
                                        ),
                                        _buildListTab(
                                          context,
                                          provider,
                                          history,
                                          emptyMessage:
                                              'No past check-ins or cancelled passes yet.',
                                          emptyIcon: Icons.history_rounded,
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
    );
  }

  Widget _buildActiveTab(
    BuildContext context,
    TicketProvider provider,
    List<Ticket> passes,
    Ticket? nextUpPass,
  ) {
    if (passes.isEmpty) {
      return const EmptyStateView(
        message: 'No active confirmed passes right now.',
        icon: Icons.confirmation_num_outlined,
      );
    }

    final remaining = nextUpPass == null
        ? passes
        : passes.where((p) => p.id != nextUpPass.id).toList();

    return RefreshIndicator(
      color: AppPalette.violet,
      onRefresh: provider.fetchMyTickets,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
        children: [
          if (nextUpPass != null) ...[
            Text(
              'NEXT UP • READY FOR GATE',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: AppPalette.mint,
              ),
            ),
            const SizedBox(height: 10),
            StaggeredEntrance(
              index: 0,
              child: _NextPassHeroCard(
                ticket: nextUpPass,
                countdown: _countdownLabel(nextUpPass.event?.eventDate),
                onOpenQr: () => context.push(
                  '/tickets/${nextUpPass.id}',
                  extra: nextUpPass,
                ),
                onCalendar: () => _exportCalendar(nextUpPass.eventId),
                onOpenEvent: () => context.push('/events/${nextUpPass.eventId}'),
                onCancel: () => _cancel(nextUpPass),
              ),
            ),
            if (remaining.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                'MORE ACTIVE PASSES',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          for (int i = 0; i < remaining.length; i++) ...[
            StaggeredEntrance(
              index: i + 1,
              child: _buildTicketCard(context, provider, remaining[i]),
            ),
            if (i < remaining.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _buildListTab(
    BuildContext context,
    TicketProvider provider,
    List<Ticket> items, {
    required String emptyMessage,
    required IconData emptyIcon,
  }) {
    if (items.isEmpty) {
      return EmptyStateView(message: emptyMessage, icon: emptyIcon);
    }
    return RefreshIndicator(
      color: AppPalette.violet,
      onRefresh: provider.fetchMyTickets,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => StaggeredEntrance(
          index: index,
          child: _buildTicketCard(context, provider, items[index]),
        ),
      ),
    );
  }

  Widget _buildTicketCard(
    BuildContext context,
    TicketProvider provider,
    Ticket registration,
  ) {
    final theme = Theme.of(context);
    final statusColor = AppPalette.statusColor(registration.status);
    final ticketColor = AppPalette.statusColor(registration.ticketStatus);
    final hasPass = registration.status == 'confirmed' ||
        registration.status == 'checked_in';
    final isCancelled = registration.status == 'cancelled';
    final canRetry = registration.ticketStatus == 'FAILED' ||
        registration.ticketStatus == 'RETRYABLE';
    final eventDate = registration.event?.eventDate.toLocal();

    return TactileScale(
      onTap: () => context.push(
        '/tickets/${registration.id}',
        extra: registration,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: theme.colorScheme.outline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.28 : 0.05,
              ),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: statusColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              registration.event?.name ?? 'Event Registration',
                              style: theme.textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (registration.event?.isPrivate ?? false) ...[
                            const StatusPill(
                              label: 'PRIVATE',
                              color: AppPalette.iris,
                              icon: Icons.lock_rounded,
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (hasPass || canRetry || registration.canCancel)
                            PopupMenuButton<String>(
                              icon: Icon(
                                Icons.more_horiz_rounded,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              onSelected: (action) async {
                                if (action == 'ticket') {
                                  context.push(
                                    '/tickets/${registration.id}',
                                    extra: registration,
                                  );
                                } else if (action == 'event') {
                                  context.push('/events/${registration.eventId}');
                                } else if (action == 'calendar') {
                                  await _exportCalendar(registration.eventId);
                                } else if (action == 'cancel') {
                                  await _cancel(registration);
                                } else if (action == 'retry') {
                                  final ok = await provider
                                      .retryTicket(registration.id);
                                  if (context.mounted) {
                                    AnimatedToast.show(
                                      context,
                                      message: ok
                                          ? 'Ticket retry queued'
                                          : provider.error ?? 'Retry failed',
                                      isError: !ok,
                                    );
                                  }
                                }
                              },
                              itemBuilder: (_) => [
                                if (hasPass)
                                  const PopupMenuItem(
                                    value: 'ticket',
                                    child: Text('Open QR Pass'),
                                  ),
                                const PopupMenuItem(
                                  value: 'event',
                                  child: Text('View Event Page'),
                                ),
                                if (registration.status == 'confirmed')
                                  const PopupMenuItem(
                                    value: 'calendar',
                                    child: Text('Add to Calendar (.ics)'),
                                  ),
                                if (canRetry)
                                  const PopupMenuItem(
                                    value: 'retry',
                                    child: Text('Retry Ticket'),
                                  ),
                                if (registration.canCancel)
                                  PopupMenuItem(
                                    value: 'cancel',
                                    child: Text(
                                      registration.status == 'pending' ||
                                              registration.status == 'waitlisted'
                                          ? 'Cancel Request'
                                          : 'Cancel Registration',
                                      style: const TextStyle(
                                        color: AppPalette.crimson,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                      if (eventDate != null ||
                          registration.event?.location != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (eventDate != null)
                              DateFormat('EEE, MMM d • h:mm a')
                                  .format(eventDate),
                            if (registration.event?.location != null)
                              registration.event!.location,
                          ].join('  •  '),
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 12),
                      const DashedDivider(),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                StatusPill(
                                  label: registration.status
                                      .replaceAll('_', ' ')
                                      .toUpperCase(),
                                  color: statusColor,
                                  showDot: hasPass,
                                ),
                                if (registration.status == 'waitlisted')
                                  StatusPill(
                                    label:
                                        'QUEUE #${registration.waitlistPosition ?? '—'}',
                                    color: AppPalette.amber,
                                  ),
                                if (registration.status == 'pending')
                                  const StatusPill(
                                    label: 'NO PASS YET',
                                    color: AppPalette.amber,
                                    icon: Icons.hourglass_top_rounded,
                                  ),
                                if (registration.status == 'cancelled' ||
                                    registration.status == 'rejected')
                                  const StatusPill(
                                    label: 'PASS INVALID',
                                    color: AppPalette.crimson,
                                    icon: Icons.block_rounded,
                                  ),
                                if (registration.status == 'confirmed')
                                  StatusPill(
                                    label: 'PASS ${registration.ticketStatus}',
                                    color: ticketColor,
                                    icon: Icons.qr_code_2_rounded,
                                  ),
                              ],
                            ),
                          ),
                          if (hasPass)
                            _InlineLinkAction(
                              label: 'Show QR',
                              color: AppPalette.emerald,
                              onTap: () => context.push(
                                '/tickets/${registration.id}',
                                extra: registration,
                              ),
                            )
                          else if (isCancelled &&
                              registration.event != null &&
                              !registration.event!.isDeleted &&
                              registration.event!.isRegistrationOpen)
                            _InlineLinkAction(
                              label: 'Register Again',
                              color: theme.colorScheme.primary,
                              onTap: () => context.push(
                                '/events/${registration.eventId}',
                              ),
                            )
                          else if (registration.status == 'pending' ||
                              registration.status == 'waitlisted')
                            _InlineLinkAction(
                              label: 'Cancel',
                              color: AppPalette.crimson,
                              onTap: () => _cancel(registration),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletStatChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _WalletStatChip({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: 16,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                Text(
                  label,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextPassHeroCard extends StatelessWidget {
  final Ticket ticket;
  final String countdown;
  final VoidCallback onOpenQr;
  final VoidCallback onCalendar;
  final VoidCallback onOpenEvent;
  final VoidCallback onCancel;

  const _NextPassHeroCard({
    required this.ticket,
    required this.countdown,
    required this.onOpenQr,
    required this.onCalendar,
    required this.onOpenEvent,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final eventDate = ticket.event?.eventDate.toLocal();

    return ClipPath(
      clipper: const TicketNotchClipper(
        notchRadius: 13,
        notchPositionFraction: 0.56,
        cornerRadius: 24,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: AppPalette.violet.withValues(alpha: 0.24),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          children: [
            HolographicSheen(
              child: EventVisualBanner(
                category: ticket.event?.category ?? 'conference',
                height: 152,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StatusPill(
                            label: countdown,
                            color: AppPalette.emerald,
                            showDot: true,
                            solid: true,
                          ),
                          if (ticket.event?.isPrivate ?? false)
                            const StatusPill(
                              label: 'INVITE ONLY',
                              color: Color(0xFF0F172A),
                              icon: Icons.lock_rounded,
                              solid: true,
                            ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ticket.event?.name ?? 'Event Pass',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (eventDate != null)
                                DateFormat('EEE, MMM d • h:mm a')
                                    .format(eventDate),
                              if (ticket.event?.location != null)
                                ticket.event!.location,
                            ].join(' • '),
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: DashedDivider(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: GradientButton(
                      label: 'Show QR Pass',
                      icon: Icons.qr_code_2_rounded,
                      height: 44,
                      borderRadius: 13,
                      colors: const [Color(0xFF10B981), Color(0xFF0D9488)],
                      onPressed: onOpenQr,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GlassIconButton(
                    icon: Icons.calendar_month_rounded,
                    tooltip: 'Add to Calendar (.ics)',
                    onPressed: onCalendar,
                  ),
                  const SizedBox(width: 8),
                  GlassIconButton(
                    icon: Icons.open_in_new_rounded,
                    tooltip: 'View Event Page',
                    onPressed: onOpenEvent,
                  ),
                  const SizedBox(width: 8),
                  GlassIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Cancel Registration',
                    iconColor: AppPalette.crimson,
                    onPressed: onCancel,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineLinkAction extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _InlineLinkAction({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(width: 3),
          Icon(Icons.arrow_forward_rounded, size: 14, color: color),
        ],
      ),
    );
  }
}
