import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:frontend/core/theme_provider.dart';
import 'package:frontend/features/admin/providers/admin_provider.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/events/providers/event_provider.dart';
import 'package:frontend/features/tickets/providers/ticket_provider.dart';
import 'package:frontend/shared/widgets/animated_confirm_dialog.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/empty_state_view.dart';
import 'package:frontend/shared/widgets/error_view.dart';
import 'package:frontend/shared/widgets/loading_view.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _searchController = TextEditingController();
  String _selectedFilter = 'All';
  final List<String> _filters = ['All', 'Upcoming', 'Private', 'Public'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().fetchMyEvents();
      context.read<AdminProvider>().fetchAnalytics();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adminProvider = context.watch<AdminProvider>();
    final authProvider = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: AmbientMeshBackground(
          intensity: 0.5,
          child: SafeArea(
            child: Column(
              children: [
                // Studio Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: Row(
                    children: [
                      const BrandLogoBadge(
                        size: 40,
                        borderRadius: 13,
                        glowIntensity: 0.34,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Organizer Studio',
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(
                              '${adminProvider.activeEventCount} active events',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      GlassIconButton(
                        icon: themeProvider.isDarkMode
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        tooltip: 'Toggle theme',
                        onPressed: themeProvider.toggleTheme,
                      ),
                      const SizedBox(width: 8),
                      GlassIconButton(
                        icon: Icons.person_outline_rounded,
                        tooltip: 'Profile',
                        onPressed: () => context.push('/profile'),
                      ),
                      const SizedBox(width: 8),
                      GlassIconButton(
                        icon: Icons.logout_rounded,
                        tooltip: 'Logout',
                        iconColor: AppPalette.crimson,
                        onPressed: () async {
                          final confirm = await AnimatedConfirmDialog.show(
                            context,
                            title: 'Sign Out',
                            message:
                                'Are you sure you want to sign out of Organizer Studio?',
                            icon: Icons.logout_rounded,
                            color: AppPalette.crimson,
                            confirmText: 'Sign Out',
                          );
                          if (confirm && context.mounted) {
                            context.read<TicketProvider>().clear();
                            context.read<EventProvider>().clearPrivateCodes();
                            await authProvider.logout();
                            if (context.mounted) context.go('/login');
                          }
                        },
                      ),
                    ],
                  ),
                ),

                // Pill Segmented TabBar
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : const Color(0xFFE9ECF5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: TabBar(
                      indicator: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: const LinearGradient(
                          colors: [AppPalette.violet, AppPalette.violetDeep],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppPalette.violet.withValues(alpha: 0.3),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      tabs: const [
                        Tab(
                          height: 40,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.event_rounded, size: 17),
                              SizedBox(width: 7),
                              Text('My Events'),
                            ],
                          ),
                        ),
                        Tab(
                          height: 40,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.insights_rounded, size: 17),
                              SizedBox(width: 7),
                              Text('Analytics'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Expanded(
                  child: TabBarView(
                    children: [
                      _buildEventsTab(adminProvider),
                      _buildAnalyticsTab(adminProvider),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push('/admin/create-event'),
          icon: const Icon(Icons.add_rounded),
          label: Text(
            'New Event',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _buildEventsTab(AdminProvider adminProvider) {
    if (adminProvider.isLoading) return const LoadingView();
    if (adminProvider.error != null) {
      return ErrorView(
        message: adminProvider.error!,
        onRetry: () => adminProvider.fetchMyEvents(),
      );
    }
    if (adminProvider.myEvents.isEmpty) {
      return const EmptyStateView(
        message: 'You have not created any events yet. Tap "New Event" to launch one.',
        icon: Icons.event_note_rounded,
      );
    }

    var filteredEvents = adminProvider.myEvents.toList();
    if (_searchController.text.isNotEmpty) {
      final query = _searchController.text.toLowerCase();
      filteredEvents =
          filteredEvents.where((e) => e.name.toLowerCase().contains(query)).toList();
    }
    if (_selectedFilter == 'Upcoming') {
      filteredEvents =
          filteredEvents.where((e) => e.eventDate.isAfter(DateTime.now())).toList();
    } else if (_selectedFilter == 'Private') {
      filteredEvents = filteredEvents.where((e) => e.isPrivate).toList();
    } else if (_selectedFilter == 'Public') {
      filteredEvents = filteredEvents.where((e) => !e.isPrivate).toList();
    }

    final theme = Theme.of(context);

    return RefreshIndicator(
      color: AppPalette.violet,
      onRefresh: () => adminProvider.fetchMyEvents(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search your events...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () =>
                                      setState(() => _searchController.clear()),
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _filters.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final filter = _filters[index];
                            final selected = _selectedFilter == filter;
                            return TactileScale(
                              onTap: () => setState(() => _selectedFilter = filter),
                              pressedScale: 0.95,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  color: selected
                                      ? AppPalette.violet
                                      : theme.colorScheme.surface,
                                  border: Border.all(
                                    color: selected
                                        ? Colors.transparent
                                        : theme.colorScheme.outline,
                                  ),
                                ),
                                child: Text(
                                  filter,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? Colors.white
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (filteredEvents.isEmpty)
                const SliverFillRemaining(
                  child: EmptyStateView(
                    message: 'No events match your filters.',
                    icon: Icons.filter_list_off_rounded,
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 96),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final event = filteredEvents[index];
                        final occupancy = event.capacity > 0
                            ? (event.registeredCount / event.capacity)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: StaggeredEntrance(
                            index: index,
                            child: Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: theme.colorScheme.outline,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  EventVisualBanner(
                                    category: event.category,
                                    height: 112,
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              StatusPill(
                                                label: event.category.toUpperCase(),
                                                color: Colors.white,
                                              ),
                                              Row(
                                                children: [
                                                  if (event.isPrivate) ...[
                                                    const StatusPill(
                                                      label: 'PRIVATE',
                                                      color: Color(0xFF0F172A),
                                                      icon: Icons.lock_rounded,
                                                      solid: true,
                                                    ),
                                                    const SizedBox(width: 6),
                                                  ],
                                                  StatusPill(
                                                    label: event.isRegistrationOpen
                                                        ? 'OPEN'
                                                        : 'CLOSED',
                                                    color: event.isRegistrationOpen
                                                        ? AppPalette.emerald
                                                        : AppPalette.crimson,
                                                    showDot:
                                                        event.isRegistrationOpen,
                                                    solid: true,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          Text(
                                            event.name,
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(color: Colors.white),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              DateFormat('EEE, MMM d • h:mm a')
                                                  .format(event.eventDate.toLocal()),
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            Text(
                                              '${event.registeredCount} / ${event.capacity} seats',
                                              style: GoogleFonts.spaceGrotesk(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: theme.colorScheme.onSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Container(
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme
                                                .surfaceContainerHighest,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                            widthFactor: occupancy,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                gradient: const LinearGradient(
                                                  colors: [
                                                    AppPalette.violet,
                                                    AppPalette.mint,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            _ActionPill(
                                              icon: Icons.people_rounded,
                                              label: 'Attendees',
                                              color: AppPalette.violet,
                                              onTap: () => context.push(
                                                '/admin/events/${event.id}/registrations',
                                                extra: event,
                                              ),
                                            ),
                                            _ActionPill(
                                              icon: Icons.edit_rounded,
                                              label: 'Edit',
                                              color: AppPalette.sky,
                                              onTap: () => context.push(
                                                '/admin/events/${event.id}/edit',
                                                extra: event,
                                              ),
                                            ),
                                            if (event.isRegistrationOpen)
                                              _ActionPill(
                                                icon: Icons.block_rounded,
                                                label: 'Close',
                                                color: AppPalette.amber,
                                                onTap: () async {
                                                  final ok = await adminProvider
                                                      .closeRegistration(event.id);
                                                  if (context.mounted) {
                                                    AnimatedToast.show(
                                                      context,
                                                      message: ok
                                                          ? 'Registration closed'
                                                          : adminProvider.error ??
                                                              'Could not close registration',
                                                      isError: !ok,
                                                    );
                                                  }
                                                },
                                              )
                                            else if (event.registrationDeadline
                                                    .isAfter(DateTime.now()) &&
                                                event.eventDate
                                                    .isAfter(DateTime.now()))
                                              _ActionPill(
                                                icon: Icons.lock_open_rounded,
                                                label: 'Reopen',
                                                color: AppPalette.emerald,
                                                onTap: () async {
                                                  final ok = await adminProvider
                                                      .reopenRegistration(event.id);
                                                  if (context.mounted) {
                                                    AnimatedToast.show(
                                                      context,
                                                      message: ok
                                                          ? 'Registration reopened!'
                                                          : adminProvider.error ??
                                                              'Could not reopen registration',
                                                      isError: !ok,
                                                    );
                                                  }
                                                },
                                              )
                                            else
                                              _ActionPill(
                                                icon: Icons.timer_off_rounded,
                                                label: 'Deadline Passed',
                                                color: const Color(0xFF64748B),
                                                onTap: () => AnimatedToast.show(
                                                  context,
                                                  message:
                                                      'Extend the registration deadline in Edit to reopen.',
                                                  isError: true,
                                                ),
                                              ),
                                            if (event.isPrivate &&
                                                event.inviteCode != null)
                                              _ActionPill(
                                                icon: Icons.qr_code_rounded,
                                                label: 'Invite',
                                                color: AppPalette.mint,
                                                onTap: () => _showShareDialog(
                                                  context,
                                                  event.inviteCode!,
                                                ),
                                              ),
                                            _ActionPill(
                                              icon: Icons.delete_outline_rounded,
                                              label: 'Delete',
                                              color: AppPalette.crimson,
                                              onTap: () =>
                                                  _deleteEvent(context, event.id),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                      childCount: filteredEvents.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnalyticsTab(AdminProvider adminProvider) {
    if (adminProvider.isAnalyticsLoading) return const LoadingView();
    if (adminProvider.analyticsError != null) {
      return ErrorView(
        message: adminProvider.analyticsError!,
        onRetry: () => adminProvider.fetchAnalytics(),
      );
    }
    if (adminProvider.analyticsSummary == null) {
      return const EmptyStateView(
        message: 'No analytics available yet.',
        icon: Icons.bar_chart_rounded,
      );
    }

    final summary = adminProvider.analyticsSummary!;
    final theme = Theme.of(context);
    final maxTop = adminProvider.topEvents.fold<int>(
      1,
      (prev, e) =>
          (e['totalRegistrations'] as int? ?? 0) > prev
              ? (e['totalRegistrations'] as int)
              : prev,
    );
    final maxCat = adminProvider.categoryWise.fold<int>(
      1,
      (prev, c) => (c['count'] as int? ?? 0) > prev ? (c['count'] as int) : prev,
    );

    return RefreshIndicator(
      color: AppPalette.violet,
      onRefresh: () => adminProvider.fetchAnalytics(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cols = constraints.maxWidth >= 820 ? 4 : 2;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 96),
                children: [
                  GridView.count(
                    crossAxisCount: cols,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.32,
                    children: [
                      _BentoMetric(
                        title: 'Confirmed',
                        value: (summary['confirmedRegistrations'] ?? 0) as num,
                        icon: Icons.check_circle_rounded,
                        color: AppPalette.emerald,
                      ),
                      _BentoMetric(
                        title: 'Checked In',
                        value: (summary['checkedInRegistrations'] ?? 0) as num,
                        icon: Icons.how_to_reg_rounded,
                        color: AppPalette.mint,
                      ),
                      _BentoMetric(
                        title: 'Pending',
                        value: (summary['pendingRegistrations'] ?? 0) as num,
                        icon: Icons.hourglass_top_rounded,
                        color: AppPalette.amber,
                      ),
                      _BentoMetric(
                        title: 'Waitlisted',
                        value: (summary['waitlistedRegistrations'] ?? 0) as num,
                        icon: Icons.queue_rounded,
                        color: const Color(0xFFF97316),
                      ),
                      _BentoMetric(
                        title: 'Rejected',
                        value: (summary['rejectedRegistrations'] ?? 0) as num,
                        icon: Icons.cancel_rounded,
                        color: AppPalette.crimson,
                      ),
                      _BentoMetric(
                        title: 'Cancelled',
                        value: (summary['cancelledRegistrations'] ?? 0) as num,
                        icon: Icons.event_busy_rounded,
                        color: AppPalette.coral,
                      ),
                      _BentoMetric(
                        title: 'Total Requests',
                        value: (summary['totalRequests'] ?? 0) as num,
                        icon: Icons.groups_rounded,
                        color: AppPalette.violet,
                      ),
                      _BentoMetric(
                        title: 'Acceptance',
                        value: (summary['acceptanceRate'] ?? 0) as num,
                        suffix: '%',
                        decimals: 1,
                        icon: Icons.auto_graph_rounded,
                        color: AppPalette.sky,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Top Performing Events
                  if (adminProvider.topEvents.isNotEmpty) ...[
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Top Performing Events',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 16),
                          ...adminProvider.topEvents.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final e = entry.value;
                            final evt = e['event'] as Map<String, dynamic>;
                            final count = (e['totalRegistrations'] as int?) ?? 0;
                            final ratio = (count / maxTop).clamp(0.0, 1.0);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: AppPalette.violet
                                              .withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '#${idx + 1}',
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: AppPalette.violet,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          evt['name'] ?? '',
                                          style: theme.textTheme.titleMedium,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        '$count reg',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: AppPalette.mint,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  TweenAnimationBuilder<double>(
                                    duration: const Duration(milliseconds: 650),
                                    curve: Curves.easeOutCubic,
                                    tween: Tween<double>(begin: 0, end: ratio),
                                    builder: (_, v, __) => Container(
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme
                                            .surfaceContainerHighest,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: v,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            gradient: const LinearGradient(
                                              colors: [
                                                AppPalette.violet,
                                                AppPalette.mint,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],

                  // Registrations by Category
                  if (adminProvider.categoryWise.isNotEmpty)
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Registrations by Category',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 16),
                          ...adminProvider.categoryWise.map((c) {
                            final name = c['category']?.toString() ?? 'Other';
                            final count = (c['count'] as int?) ?? 0;
                            final ratio = (count / maxCat).clamp(0.0, 1.0);
                            final colors = AppPalette.categoryGradient(name);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        name.toUpperCase(),
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.9,
                                        ),
                                      ),
                                      Text(
                                        '$count',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontWeight: FontWeight.w800,
                                          color: colors[1],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 7),
                                  TweenAnimationBuilder<double>(
                                    duration: const Duration(milliseconds: 650),
                                    curve: Curves.easeOutCubic,
                                    tween: Tween<double>(begin: 0, end: ratio),
                                    builder: (_, v, __) => Container(
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme
                                            .surfaceContainerHighest,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: v,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            gradient: LinearGradient(
                                              colors: [colors[0], colors[2]],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _deleteEvent(BuildContext context, String eventId) async {
    final confirm = await AnimatedConfirmDialog.show(
      context,
      title: 'Delete Event',
      message:
          'This cancels active registrations, invalidates issued passes, and removes the event. This cannot be undone.',
      icon: Icons.delete_outline_rounded,
      color: AppPalette.crimson,
      confirmText: 'Delete Event',
    );
    if (confirm && context.mounted) {
      context.read<AdminProvider>().deleteEvent(eventId);
    }
  }

  void _showShareDialog(BuildContext context, String inviteCode) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => const SizedBox.shrink(),
      transitionBuilder: (ctx, animation, _, __) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1.0).animate(curved),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Material(
                    color: Colors.transparent,
                    child: GlassCard(
                      padding: const EdgeInsets.all(26),
                      borderRadius: 28,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Private Invite Code',
                            style: Theme.of(ctx).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Share this QR or code only with invited guests.',
                            textAlign: TextAlign.center,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: QrImageView(
                              data: inviteCode,
                              version: QrVersions.auto,
                              size: 185,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SelectableText(
                            inviteCode,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.2,
                              color: AppPalette.violet,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: const Text('Close'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: GradientButton(
                                  label: 'Copy Code',
                                  icon: Icons.copy_rounded,
                                  height: 48,
                                  borderRadius: 14,
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: inviteCode),
                                    );
                                    if (context.mounted) {
                                      AnimatedToast.show(
                                        context,
                                        message: 'Invite code copied!',
                                      );
                                    }
                                    Navigator.of(ctx).pop();
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      onTap: onTap,
      pressedScale: 0.94,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoMetric extends StatelessWidget {
  final String title;
  final num value;
  final String suffix;
  final int decimals;
  final IconData icon;
  final Color color;

  const _BentoMetric({
    required this.title,
    required this.value,
    this.suffix = '',
    this.decimals = 0,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.26)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.12),
            theme.colorScheme.surface,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedCounter(
                value: value,
                suffix: suffix,
                decimals: decimals,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
