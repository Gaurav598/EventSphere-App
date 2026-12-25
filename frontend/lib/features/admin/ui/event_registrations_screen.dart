import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/websocket_service.dart';
import 'package:frontend/features/admin/providers/admin_provider.dart';
import 'package:frontend/features/events/models/event.dart';
import 'package:frontend/shared/widgets/animated_confirm_dialog.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/empty_state_view.dart';
import 'package:frontend/shared/widgets/error_view.dart';
import 'package:frontend/shared/widgets/loading_view.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class EventRegistrationsScreen extends StatefulWidget {
  final Event event;

  const EventRegistrationsScreen({super.key, required this.event});

  @override
  State<EventRegistrationsScreen> createState() =>
      _EventRegistrationsScreenState();
}

class _EventRegistrationsScreenState extends State<EventRegistrationsScreen> {
  List<Map<String, dynamic>> _registrations = [];
  bool _isLoading = true;
  String? _error;
  StreamSubscription? _wsSubscription;

  @override
  void initState() {
    super.initState();
    _loadRegistrations();
    _wsSubscription = WebSocketService().stream.listen((message) {
      final type = message['type'];
      final eventId = message['eventId'];
      if ((type == 'REGISTRATION_UPDATE' || type == 'TICKET_READY') &&
          (eventId == null || eventId == widget.event.id)) {
        _loadRegistrations(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadRegistrations({bool silent = false}) async {
    if (!silent && mounted) setState(() => _isLoading = true);
    final provider = context.read<AdminProvider>();
    final data = await provider.getEventRegistrations(widget.event.id);
    if (!mounted) return;
    setState(() {
      _registrations = data;
      _error = silent ? _error : provider.error;
      _isLoading = false;
    });
  }

  Future<void> _exportCsv() async {
    final csvData =
        await context.read<AdminProvider>().exportRegistrations(widget.event.id);
    if (csvData == null || !mounted) {
      if (mounted) {
        AnimatedToast.show(
          context,
          message: 'Failed to export registrations',
          isError: true,
        );
      }
      return;
    }
    if (kIsWeb) {
      final uri =
          Uri.parse('data:text/csv;charset=utf-8,${Uri.encodeComponent(csvData)}');
      if (!await launchUrl(uri) && mounted) {
        AnimatedToast.show(
          context,
          message: 'Could not open CSV export',
          isError: true,
        );
      }
      return;
    }
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/registrations_${widget.event.id}.csv');
      await file.writeAsString(csvData);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: '${widget.event.name} registrations',
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (error) {
      if (mounted) {
        AnimatedToast.show(
          context,
          message: 'Failed to save CSV: $error',
          isError: true,
        );
      }
    }
  }

  Future<void> _updateStatus(
    Map<String, dynamic> registration,
    String status,
  ) async {
    final provider = context.read<AdminProvider>();
    final success = await provider.updateRegistrationStatus(
      registration['registrationId'],
      status,
    );
    if (!mounted) return;
    if (success) {
      await _loadRegistrations();
      if (mounted) {
        AnimatedToast.show(
          context,
          message: 'Registration ${status.replaceAll('_', ' ')}',
          isError: false,
        );
      }
    } else {
      AnimatedToast.show(
        context,
        message: provider.error ?? 'Status update failed',
        isError: true,
      );
    }
  }

  Future<void> _cancel(Map<String, dynamic> registration) async {
    final confirmed = await AnimatedConfirmDialog.show(
      context,
      title: 'Cancel Registration',
      message:
          'Release this attendee’s seat? The next waitlisted attendee may be promoted automatically.',
      icon: Icons.person_remove_outlined,
      color: AppPalette.crimson,
      confirmText: 'Cancel Spot',
    );
    if (confirmed && mounted) await _updateStatus(registration, 'cancelled');
  }

  List<Map<String, dynamic>> _withStatus(Set<String> statuses) =>
      _registrations.where((item) => statuses.contains(item['status'])).toList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final title = widget.event.name;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const LoadingView(),
      );
    }
    if (_error != null && _registrations.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ErrorView(message: _error!, onRetry: _loadRegistrations),
      );
    }

    final groups = <({String label, Set<String> statuses})>[
      (label: 'Pending', statuses: {'pending'}),
      (label: 'Confirmed', statuses: {'confirmed'}),
      (label: 'Checked in', statuses: {'checked_in'}),
      (label: 'Waitlist', statuses: {'waitlisted'}),
      (label: 'History', statuses: {'rejected', 'cancelled'}),
    ];

    return DefaultTabController(
      length: groups.length,
      child: Scaffold(
        body: AmbientMeshBackground(
          intensity: 0.45,
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 16, 8),
                  child: Row(
                    children: [
                      GlassIconButton(
                        icon: Icons.arrow_back_rounded,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: theme.textTheme.titleLarge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${_registrations.length} total registrations',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      GlassIconButton(
                        icon: Icons.qr_code_scanner_rounded,
                        tooltip: 'Scan signed ticket',
                        active: true,
                        onPressed: () =>
                            context.push('/admin/events/${widget.event.id}/scan'),
                      ),
                      const SizedBox(width: 8),
                      GlassIconButton(
                        icon: Icons.download_rounded,
                        tooltip: 'Export CSV',
                        onPressed: _exportCsv,
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : const Color(0xFFE9ECF5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      indicator: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: const LinearGradient(
                          colors: [AppPalette.violet, AppPalette.violetDeep],
                        ),
                      ),
                      tabs: [
                        for (final group in groups)
                          Tab(
                            height: 36,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '${group.label} (${_withStatus(group.statuses).length})',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                Expanded(
                  child: TabBarView(
                    children: [
                      for (final group in groups)
                        _buildList(group.label, _withStatus(group.statuses)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(String label, List<Map<String, dynamic>> registrations) {
    if (registrations.isEmpty) {
      return EmptyStateView(
        message: 'No ${label.toLowerCase()} registrations yet.',
        icon: Icons.group_off_rounded,
      );
    }

    final theme = Theme.of(context);
    return RefreshIndicator(
      color: AppPalette.violet,
      onRefresh: _loadRegistrations,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            itemCount: registrations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final registration = registrations[index];
              final user =
                  Map<String, dynamic>.from(registration['user'] ?? const {});
              final name = user['name']?.toString() ?? 'Unknown attendee';
              final email = user['email']?.toString() ?? '';
              final status = registration['status']?.toString() ?? 'unknown';
              final ticketStatus =
                  registration['ticketStatus']?.toString() ?? 'NOT_REQUIRED';
              final statusColor = AppPalette.statusColor(status);

              return StaggeredEntrance(
                index: index,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: statusColor.withValues(alpha: 0.14),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.35),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: statusColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: theme.textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              email,
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                StatusPill(
                                  label: status.replaceAll('_', ' ').toUpperCase(),
                                  color: statusColor,
                                  showDot: status == 'confirmed' ||
                                      status == 'checked_in',
                                ),
                                if (status == 'confirmed')
                                  StatusPill(
                                    label: 'PASS $ticketStatus',
                                    color: AppPalette.statusColor(ticketStatus),
                                  ),
                                if (status == 'waitlisted' &&
                                    registration['waitlistSequence'] != null)
                                  StatusPill(
                                    label:
                                        'QUEUE #${registration['waitlistSequence']}',
                                    color: AppPalette.amber,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (status == 'pending')
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GlassIconButton(
                              icon: Icons.check_rounded,
                              tooltip: 'Approve',
                              iconColor: AppPalette.emerald,
                              onPressed: () =>
                                  _updateStatus(registration, 'confirmed'),
                            ),
                            const SizedBox(width: 6),
                            GlassIconButton(
                              icon: Icons.close_rounded,
                              tooltip: 'Reject',
                              iconColor: AppPalette.crimson,
                              onPressed: () =>
                                  _updateStatus(registration, 'rejected'),
                            ),
                          ],
                        )
                      else if ({'confirmed', 'waitlisted'}.contains(status))
                        GlassIconButton(
                          icon: Icons.person_remove_outlined,
                          tooltip: 'Cancel registration',
                          iconColor: AppPalette.crimson,
                          onPressed: () => _cancel(registration),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
