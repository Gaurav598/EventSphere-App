import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/theme_provider.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/events/models/event.dart';
import 'package:frontend/features/events/providers/event_provider.dart';
import 'package:frontend/features/tickets/providers/ticket_provider.dart';
import 'package:frontend/shared/widgets/animated_confirm_dialog.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/empty_state_view.dart';
import 'package:frontend/shared/widgets/error_view.dart';
import 'package:frontend/shared/widgets/event_card.dart';
import 'package:frontend/shared/widgets/loading_view.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class EventListScreen extends StatefulWidget {
  const EventListScreen({super.key});

  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'All';
  final List<String> _categories = [
    'All',
    'Conference',
    'Workshop',
    'Meetup',
    'Social',
    'Other',
  ];
  DateTime? _dateFrom;
  DateTime? _dateTo;
  bool _favoritesOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EventProvider>().fetchEvents();
      context.read<EventProvider>().fetchFavorites();
      context.read<TicketProvider>().fetchMyTickets();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshEvents() async {
    final query = _searchController.text.trim();
    final ticketFuture = context.read<TicketProvider>().fetchMyTickets();
    if (query.isNotEmpty) {
      await Future.wait([
        context.read<EventProvider>().searchEvents(
              query,
              dateFrom: _dateFrom,
              dateTo: _dateTo,
            ),
        ticketFuture,
      ]);
      return;
    }
    await Future.wait([
      context.read<EventProvider>().fetchEvents(
            category: _selectedCategory == 'All'
                ? null
                : _selectedCategory.toLowerCase(),
            dateFrom: _dateFrom,
            dateTo: _dateTo,
          ),
      ticketFuture,
    ]);
  }

  List<Event> _mergeApprovedPrivateEvents(
    List<Event> publicEvents,
    TicketProvider ticketProvider,
  ) {
    final merged = List<Event>.from(publicEvents);
    final seenIds = merged.map((e) => e.id).toSet();
    final query = _searchController.text.trim().toLowerCase();
    final selectedCat = _selectedCategory.toLowerCase();

    for (final reg in ticketProvider.approvedPrivateRegistrations) {
      final event = reg.event;
      if (event == null || seenIds.contains(event.id) || event.isDeleted) {
        continue;
      }
      if (selectedCat != 'all' &&
          query.isEmpty &&
          event.category.toLowerCase() != selectedCat) {
        continue;
      }
      if (query.isNotEmpty) {
        final haystack =
            '${event.name} ${event.category} ${event.location}'.toLowerCase();
        if (!haystack.contains(query)) continue;
      }
      if (_dateFrom != null && event.eventDate.isBefore(_dateFrom!)) {
        continue;
      }
      if (_dateTo != null && event.eventDate.isAfter(_dateTo!)) {
        continue;
      }
      merged.insert(0, event);
      seenIds.add(event.id);
    }
    return merged;
  }

  @override
  Widget build(BuildContext context) {
    final eventProvider = context.watch<EventProvider>();
    final ticketProvider = context.watch<TicketProvider>();
    final authProvider = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final visibleEvents = _favoritesOnly
        ? eventProvider.favoriteEvents
            .where((e) {
              if (!e.isPrivate) return true;
              final reg = ticketProvider.registrationForEvent(e.id);
              return reg != null &&
                  (reg.status == 'confirmed' || reg.status == 'checked_in');
            })
            .toList()
        : _mergeApprovedPrivateEvents(eventProvider.events, ticketProvider);
    final userName = authProvider.user?.name.split(' ').first ?? 'Guest';

    return Scaffold(
      body: AmbientMeshBackground(
        intensity: 0.55,
        child: SafeArea(
          child: RefreshIndicator(
            color: AppPalette.violet,
            onRefresh: _refreshEvents,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final crossAxisCount = width >= 1120
                    ? 3
                    : width >= 720
                        ? 2
                        : 1;
                final horizontalPad = width >= 960 ? 32.0 : 18.0;

                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    // Top Editorial Nav Bar
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          14,
                          horizontalPad,
                          8,
                        ),
                        child: Row(
                          children: [
                            const BrandLogoBadge(
                              size: 38,
                              borderRadius: 12,
                              glowIntensity: 0.32,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                'EventSphere',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  letterSpacing: -0.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            GlassIconButton(
                              icon: _favoritesOnly
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              tooltip: _favoritesOnly
                                  ? 'Show all events'
                                  : 'Show favorites',
                              active: _favoritesOnly,
                              onPressed: () =>
                                  setState(() => _favoritesOnly = !_favoritesOnly),
                            ),
                            const SizedBox(width: 8),
                            GlassIconButton(
                              icon: Icons.vpn_key_rounded,
                              tooltip: 'Join Private Event',
                              onPressed: () => _showJoinPrivateDialog(context),
                            ),
                            const SizedBox(width: 8),
                            Builder(
                              builder: (context) {
                                final activeCount = ticketProvider.myTickets
                                    .where((t) => t.status == 'confirmed')
                                    .length;
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    GlassIconButton(
                                      icon: Icons.confirmation_num_rounded,
                                      tooltip: activeCount > 0
                                          ? 'My Passes ($activeCount active)'
                                          : 'My Passes & Requests',
                                      active: activeCount > 0,
                                      onPressed: () => context.push('/tickets'),
                                    ),
                                    if (activeCount > 0)
                                      Positioned(
                                        top: -4,
                                        right: -4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5.5,
                                            vertical: 2,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 18,
                                            minHeight: 18,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppPalette.emerald,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: theme
                                                  .scaffoldBackgroundColor,
                                              width: 1.5,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppPalette.emerald
                                                    .withValues(alpha: 0.5),
                                                blurRadius: 8,
                                              ),
                                            ],
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            activeCount > 9
                                                ? '9+'
                                                : '$activeCount',
                                            style: GoogleFonts.spaceGrotesk(
                                              color: Colors.white,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              height: 1.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            GlassIconButton(
                              icon: themeProvider.isDarkMode
                                  ? Icons.light_mode_rounded
                                  : Icons.dark_mode_rounded,
                              tooltip: 'Toggle theme',
                              onPressed: themeProvider.toggleTheme,
                            ),
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              tooltip: 'Account',
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              onSelected: (value) async {
                                if (value == 'profile') {
                                  context.push('/profile');
                                } else if (value == 'logout') {
                                  final confirm =
                                      await AnimatedConfirmDialog.show(
                                    context,
                                    title: 'Sign Out',
                                    message:
                                        'Are you sure you want to sign out of EventSphere?',
                                    icon: Icons.logout_rounded,
                                    color: AppPalette.crimson,
                                    confirmText: 'Sign Out',
                                  );
                                  if (confirm && context.mounted) {
                                    context.read<TicketProvider>().clear();
                                    context
                                        .read<EventProvider>()
                                        .clearPrivateCodes();
                                    await authProvider.logout();
                                    if (context.mounted) context.go('/login');
                                  }
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'profile',
                                  child: Row(
                                    children: [
                                      Icon(Icons.person_outline_rounded, size: 19),
                                      SizedBox(width: 10),
                                      Text('Profile & Security'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'logout',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.logout_rounded,
                                        size: 19,
                                        color: AppPalette.crimson,
                                      ),
                                      SizedBox(width: 10),
                                      Text(
                                        'Sign Out',
                                        style: TextStyle(color: AppPalette.crimson),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(13),
                                  gradient: LinearGradient(
                                    colors: [
                                      AppPalette.violet.withValues(alpha: 0.25),
                                      AppPalette.mint.withValues(alpha: 0.18),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: AppPalette.violet.withValues(alpha: 0.4),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  userName.isNotEmpty
                                      ? userName[0].toUpperCase()
                                      : 'G',
                                  style: GoogleFonts.spaceGrotesk(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Hero Heading + Search & Filters
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          18,
                          horizontalPad,
                          8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _favoritesOnly
                                  ? 'Saved collection'
                                  : 'Hello, $userName',
                              style: theme.textTheme.displaySmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _favoritesOnly
                                  ? 'Events you bookmarked across EventSphere'
                                  : 'Discover curated conferences, workshops & live meetups',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 22),

                            // Search + Date Filter Row
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _searchController,
                                    decoration: InputDecoration(
                                      hintText: 'Search events, cities, categories...',
                                      prefixIcon: const Icon(Icons.search_rounded),
                                      suffixIcon: _searchController.text.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(Icons.close_rounded),
                                              onPressed: () {
                                                _searchController.clear();
                                                _refreshEvents();
                                                setState(() {});
                                              },
                                            )
                                          : null,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                    onSubmitted: (query) =>
                                        eventProvider.searchEvents(
                                      query,
                                      dateFrom: _dateFrom,
                                      dateTo: _dateTo,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                TactileScale(
                                  onTap: () async {
                                    final today =
                                        DateUtils.dateOnly(DateTime.now());
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _dateFrom ?? today,
                                      firstDate: today,
                                      lastDate:
                                          today.add(const Duration(days: 730)),
                                    );
                                    if (picked != null && mounted) {
                                      setState(() {
                                        _dateFrom = picked;
                                        _dateTo = null;
                                      });
                                      _refreshEvents();
                                    }
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    height: 54,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _dateFrom != null
                                          ? AppPalette.violet.withValues(alpha: 0.16)
                                          : (isDark
                                              ? Colors.white.withValues(alpha: 0.045)
                                              : const Color(0xFFF1F3F9)),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: _dateFrom != null
                                            ? AppPalette.violet.withValues(alpha: 0.5)
                                            : theme.colorScheme.outline,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.calendar_month_rounded,
                                          size: 19,
                                          color: _dateFrom != null
                                              ? AppPalette.violet
                                              : theme.colorScheme.onSurfaceVariant,
                                        ),
                                        if (_dateFrom != null) ...[
                                          const SizedBox(width: 7),
                                          Text(
                                            DateFormat('d MMM').format(_dateFrom!),
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppPalette.violet,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          GestureDetector(
                                            onTap: () {
                                              setState(() {
                                                _dateFrom = null;
                                                _dateTo = null;
                                              });
                                              _refreshEvents();
                                            },
                                            child: const Icon(
                                              Icons.close_rounded,
                                              size: 16,
                                              color: AppPalette.violet,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            // Animated Category Pills
                            if (!_favoritesOnly) ...[
                              SizedBox(
                                height: 40,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _categories.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, index) {
                                    final category = _categories[index];
                                    final isSelected =
                                        _selectedCategory == category;
                                    return TactileScale(
                                      onTap: () {
                                        setState(
                                            () => _selectedCategory = category);
                                        _refreshEvents();
                                      },
                                      pressedScale: 0.95,
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 220),
                                        curve: Curves.easeOutCubic,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          gradient: isSelected
                                              ? const LinearGradient(
                                                  colors: [
                                                    AppPalette.violet,
                                                    AppPalette.violetDeep,
                                                  ],
                                                )
                                              : null,
                                          color: isSelected
                                              ? null
                                              : theme.colorScheme.surface,
                                          border: Border.all(
                                            color: isSelected
                                                ? Colors.transparent
                                                : theme.colorScheme.outline,
                                          ),
                                          boxShadow: isSelected
                                              ? [
                                                  BoxShadow(
                                                    color: AppPalette.violet
                                                        .withValues(alpha: 0.3),
                                                    blurRadius: 12,
                                                    offset: const Offset(0, 4),
                                                  ),
                                                ]
                                              : null,
                                        ),
                                        child: Text(
                                          category,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: isSelected
                                                ? Colors.white
                                                : theme.colorScheme
                                                    .onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],

                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _favoritesOnly
                                      ? 'Bookmarked Events'
                                      : 'Upcoming Experiences',
                                  style: theme.textTheme.titleLarge,
                                ),
                                StatusPill(
                                  label: '${visibleEvents.length} SHOWN',
                                  color: AppPalette.violet,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                    ),

                    // States / Event Grid or List
                    if (eventProvider.isLoading)
                      const SliverFillRemaining(child: LoadingView())
                    else if (eventProvider.error != null)
                      SliverFillRemaining(
                        child: ErrorView(
                          message: eventProvider.error!,
                          onRetry: _refreshEvents,
                        ),
                      )
                    else if (visibleEvents.isEmpty)
                      SliverFillRemaining(
                        child: EmptyStateView(
                          message: _favoritesOnly
                              ? 'No bookmarked events yet. Tap the bookmark icon on any event to save it.'
                              : 'No events found for this category or search.',
                          icon: _favoritesOnly
                              ? Icons.bookmark_border_rounded
                              : Icons.event_busy_rounded,
                        ),
                      )
                    else if (crossAxisCount == 1)
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final event = visibleEvents[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 18),
                                child: StaggeredEntrance(
                                  index: index,
                                  child: EventCard(
                                    event: event,
                                    onTap: () =>
                                        context.push('/events/${event.id}'),
                                    isFavorite:
                                        eventProvider.isFavorite(event.id),
                                    registrationStatus: ticketProvider
                                        .registrationForEvent(event.id)
                                        ?.status,
                                    onFavoriteToggle: () =>
                                        _toggleFavorite(context, event.id),
                                  ),
                                ),
                              );
                            },
                            childCount: visibleEvents.length,
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            crossAxisSpacing: 18,
                            mainAxisSpacing: 18,
                            mainAxisExtent: 382,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final event = visibleEvents[index];
                              return StaggeredEntrance(
                                index: index,
                                child: EventCard(
                                  event: event,
                                  onTap: () =>
                                      context.push('/events/${event.id}'),
                                  isFavorite: eventProvider.isFavorite(event.id),
                                  registrationStatus: ticketProvider
                                      .registrationForEvent(event.id)
                                      ?.status,
                                  onFavoriteToggle: () =>
                                      _toggleFavorite(context, event.id),
                                ),
                              );
                            },
                            childCount: visibleEvents.length,
                          ),
                        ),
                      ),

                    // Pagination Pill Bar
                    if (!_favoritesOnly &&
                        eventProvider.pagination != null &&
                        eventProvider.pagination!.totalPages > 1)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: GlassCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              borderRadius: 999,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Previous page',
                                    onPressed:
                                        eventProvider.pagination!.page > 1
                                            ? () => _goToPage(
                                                eventProvider.pagination!.page -
                                                    1)
                                            : null,
                                    icon: const Icon(Icons.chevron_left_rounded),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      'Page ${eventProvider.pagination!.page} / ${eventProvider.pagination!.totalPages}',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Next page',
                                    onPressed: eventProvider.pagination!.page <
                                            eventProvider.pagination!.totalPages
                                        ? () => _goToPage(
                                            eventProvider.pagination!.page + 1)
                                        : null,
                                    icon:
                                        const Icon(Icons.chevron_right_rounded),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    const SliverPadding(padding: EdgeInsets.only(bottom: 36)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _goToPage(int page) {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      context.read<EventProvider>().searchEvents(
            query,
            page: page,
            dateFrom: _dateFrom,
            dateTo: _dateTo,
          );
    } else {
      context.read<EventProvider>().fetchEvents(
            page: page,
            category:
                _selectedCategory == 'All' ? null : _selectedCategory.toLowerCase(),
            dateFrom: _dateFrom,
            dateTo: _dateTo,
          );
    }
  }

  Future<void> _toggleFavorite(BuildContext context, String eventId) async {
    final updated = await context.read<EventProvider>().toggleFavorite(eventId);
    if (!context.mounted) return;
    AnimatedToast.show(
      context,
      message: updated ? 'Favorites updated' : 'Could not update favorites',
      isError: !updated,
    );
  }

  void _showJoinPrivateDialog(BuildContext context) {
    final codeController = TextEditingController();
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
                constraints: const BoxConstraints(maxWidth: 400),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Material(
                    color: Colors.transparent,
                    child: GlassCard(
                      padding: const EdgeInsets.all(26),
                      borderRadius: 28,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: AppPalette.violet.withValues(alpha: 0.16),
                                ),
                                child: const Icon(
                                  Icons.vpn_key_rounded,
                                  color: AppPalette.violet,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Private Event Access',
                                      style: Theme.of(ctx).textTheme.titleLarge,
                                    ),
                                    Text(
                                      'Enter the organizer invite code',
                                      style: Theme.of(ctx).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: codeController,
                            textCapitalization: TextCapitalization.characters,
                            style: GoogleFonts.spaceGrotesk(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'PRV-XXXXXXXXXX',
                              prefixIcon: Icon(Icons.lock_open_rounded),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: const Text('Cancel'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: GradientButton(
                                  label: 'Unlock Event',
                                  height: 48,
                                  borderRadius: 14,
                                  onPressed: () async {
                                    final code = codeController.text.trim();
                                    if (code.isEmpty) return;
                                    Navigator.of(ctx).pop();
                                    final provider =
                                        context.read<EventProvider>();
                                    final eventId =
                                        await provider.resolveInviteCode(code);
                                    if (eventId != null && context.mounted) {
                                      context.push('/events/$eventId');
                                    } else if (context.mounted) {
                                      AnimatedToast.show(
                                        context,
                                        message:
                                            provider.error ?? 'Invalid Code',
                                        isError: true,
                                      );
                                    }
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
