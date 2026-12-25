import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TicketProvider>().fetchMyTickets();
    });
  }

  Future<void> _cancel(Ticket ticket) async {
    final confirmed = await AnimatedConfirmDialog.show(
      context,
      title: 'Cancel Registration',
      message:
          'Release your spot for ${ticket.event?.name ?? 'this event'}? Any issued pass will be invalidated.',
      icon: Icons.event_busy_rounded,
      color: AppPalette.crimson,
      confirmText: 'Cancel Spot',
    );
    if (!confirmed || !mounted) return;
    final provider = context.read<TicketProvider>();
    final success = await provider.cancel(ticket.id);
    if (!mounted) return;
    AnimatedToast.show(
      context,
      message: success
          ? 'Registration cancelled'
          : provider.error ?? 'Cancellation failed',
      isError: !success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TicketProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('My Passes & Registrations'),
      ),
      body: AmbientMeshBackground(
        intensity: 0.45,
        child: SafeArea(
          child: provider.isLoading && provider.myTickets.isEmpty
              ? const LoadingView()
              : provider.error != null && provider.myTickets.isEmpty
                  ? ErrorView(
                      message: provider.error!,
                      onRetry: provider.fetchMyTickets,
                    )
                  : provider.myTickets.isEmpty
                      ? const EmptyStateView(
                          message: 'You have no event passes or registrations yet.',
                          icon: Icons.confirmation_num_outlined,
                        )
                      : RefreshIndicator(
                          color: AppPalette.violet,
                          onRefresh: provider.fetchMyTickets,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                                itemCount: provider.myTickets.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 14),
                                itemBuilder: (context, index) {
                                  final registration = provider.myTickets[index];
                                  final statusColor =
                                      AppPalette.statusColor(registration.status);
                                  final ticketColor = AppPalette.statusColor(
                                    registration.ticketStatus,
                                  );
                                  final hasPass =
                                      registration.status == 'confirmed' ||
                                          registration.status == 'checked_in';
                                  final eventDate =
                                      registration.event?.eventDate.toLocal();

                                  return StaggeredEntrance(
                                    index: index,
                                    child: TactileScale(
                                      onTap: () => context.push(
                                        '/tickets/${registration.id}',
                                        extra: registration,
                                      ),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.surface,
                                          borderRadius: BorderRadius.circular(22),
                                          border: Border.all(
                                            color: theme.colorScheme.outline,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: theme.brightness ==
                                                        Brightness.dark
                                                    ? 0.3
                                                    : 0.05,
                                              ),
                                              blurRadius: 20,
                                              offset: const Offset(0, 8),
                                            ),
                                          ],
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: IntrinsicHeight(
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              // Color-coded Pass Rail
                                              Container(
                                                width: 6,
                                                color: statusColor,
                                              ),
                                              Expanded(
                                                child: Padding(
                                                  padding: const EdgeInsets.all(18),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              registration.event
                                                                      ?.name ??
                                                                  'Event Registration',
                                                              style: theme
                                                                  .textTheme
                                                                  .titleLarge,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                            ),
                                                          ),
                                                          if (hasPass ||
                                                              registration
                                                                      .ticketStatus ==
                                                                  'FAILED' ||
                                                              registration
                                                                      .ticketStatus ==
                                                                  'RETRYABLE' ||
                                                              registration
                                                                  .canCancel)
                                                            PopupMenuButton<String>(
                                                            icon: Icon(
                                                              Icons
                                                                  .more_horiz_rounded,
                                                              color: theme
                                                                  .colorScheme
                                                                  .onSurfaceVariant,
                                                            ),
                                                            shape:
                                                                RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          16),
                                                            ),
                                                            onSelected:
                                                                (action) async {
                                                              if (action ==
                                                                  'ticket') {
                                                                context.push(
                                                                  '/tickets/${registration.id}',
                                                                  extra:
                                                                      registration,
                                                                );
                                                              } else if (action ==
                                                                  'cancel') {
                                                                await _cancel(
                                                                    registration);
                                                              } else if (action ==
                                                                  'retry') {
                                                                final ok = await provider
                                                                    .retryTicket(
                                                                  registration.id,
                                                                );
                                                                if (context
                                                                    .mounted) {
                                                                  AnimatedToast
                                                                      .show(
                                                                    context,
                                                                    message: ok
                                                                        ? 'Ticket retry queued'
                                                                        : provider
                                                                                .error ??
                                                                            'Retry failed',
                                                                    isError: !ok,
                                                                  );
                                                                }
                                                              }
                                                            },
                                                            itemBuilder: (_) => [
                                                              if (registration
                                                                          .ticketStatus ==
                                                                      'READY' ||
                                                                  hasPass)
                                                                const PopupMenuItem(
                                                                  value: 'ticket',
                                                                  child: Text(
                                                                      'Open QR Pass'),
                                                                ),
                                                              if (registration
                                                                          .ticketStatus ==
                                                                      'FAILED' ||
                                                                  registration
                                                                          .ticketStatus ==
                                                                      'RETRYABLE')
                                                                const PopupMenuItem(
                                                                  value: 'retry',
                                                                  child: Text(
                                                                      'Retry Ticket'),
                                                                ),
                                                              if (registration
                                                                  .canCancel)
                                                                const PopupMenuItem(
                                                                  value: 'cancel',
                                                                  child: Text(
                                                                    'Cancel Registration',
                                                                    style: TextStyle(
                                                                      color: AppPalette
                                                                          .crimson,
                                                                    ),
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                      if (eventDate != null ||
                                                          registration.event
                                                                  ?.location !=
                                                              null) ...[
                                                        const SizedBox(height: 4),
                                                        Text(
                                                          [
                                                            if (eventDate != null)
                                                              DateFormat(
                                                                'EEE, MMM d • h:mm a',
                                                              ).format(eventDate),
                                                            if (registration.event
                                                                    ?.location !=
                                                                null)
                                                              registration
                                                                  .event!.location,
                                                          ].join('  •  '),
                                                          style: theme
                                                              .textTheme.bodySmall,
                                                          maxLines: 1,
                                                          overflow:
                                                              TextOverflow.ellipsis,
                                                        ),
                                                      ],
                                                      const SizedBox(height: 14),
                                                      const DashedDivider(),
                                                      const SizedBox(height: 14),
                                                      Row(
                                                        children: [
                                                          Expanded(
                                                            child: Wrap(
                                                              spacing: 8,
                                                              runSpacing: 6,
                                                              children: [
                                                                StatusPill(
                                                                  label: registration
                                                                      .status
                                                                      .replaceAll(
                                                                          '_', ' ')
                                                                      .toUpperCase(),
                                                                  color:
                                                                      statusColor,
                                                                  showDot:
                                                                      hasPass,
                                                                ),
                                                                if (registration
                                                                        .status ==
                                                                    'waitlisted')
                                                                  StatusPill(
                                                                    label:
                                                                        'QUEUE #${registration.waitlistPosition ?? '—'}',
                                                                    color: AppPalette
                                                                        .amber,
                                                                  ),
                                                                if (registration
                                                                        .status ==
                                                                    'pending')
                                                                  const StatusPill(
                                                                    label:
                                                                        'NO PASS YET',
                                                                    color: AppPalette
                                                                        .amber,
                                                                    icon: Icons
                                                                        .hourglass_top_rounded,
                                                                  ),
                                                                if (registration
                                                                        .status ==
                                                                    'cancelled' ||
                                                                    registration
                                                                            .status ==
                                                                        'rejected')
                                                                  const StatusPill(
                                                                    label:
                                                                        'PASS INVALID',
                                                                    color: AppPalette
                                                                        .crimson,
                                                                    icon: Icons
                                                                        .block_rounded,
                                                                  ),
                                                                if (registration
                                                                        .status ==
                                                                    'confirmed')
                                                                  StatusPill(
                                                                    label:
                                                                        'PASS ${registration.ticketStatus}',
                                                                    color:
                                                                        ticketColor,
                                                                    icon: Icons
                                                                        .qr_code_2_rounded,
                                                                  ),
                                                              ],
                                                            ),
                                                          ),
                                                          if (hasPass)
                                                            Row(
                                                              mainAxisSize:
                                                                  MainAxisSize.min,
                                                              children: [
                                                                Text(
                                                                  'View Pass',
                                                                  style: GoogleFonts
                                                                      .plusJakartaSans(
                                                                    fontSize: 12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: theme
                                                                        .colorScheme
                                                                        .primary,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    width: 4),
                                                                Icon(
                                                                  Icons
                                                                      .arrow_forward_rounded,
                                                                  size: 15,
                                                                  color: theme
                                                                      .colorScheme
                                                                      .primary,
                                                                ),
                                                              ],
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
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
        ),
      ),
    );
  }
}
