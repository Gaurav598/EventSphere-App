import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/validators.dart';
import 'package:frontend/features/admin/providers/admin_provider.dart';
import 'package:frontend/features/events/models/event.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class EditEventScreen extends StatefulWidget {
  final Event event;

  const EditEventScreen({super.key, required this.event});

  @override
  State<EditEventScreen> createState() => _EditEventScreenState();
}

class _EditEventScreenState extends State<EditEventScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _categoryController;
  late TextEditingController _locationController;
  late TextEditingController _capacityController;

  late DateTime? _eventDate;
  late DateTime? _eventEndDate;
  late DateTime? _registrationDeadline;
  late bool _isPrivate;
  late bool _allowWaitlist;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.event.name);
    _descController = TextEditingController(text: widget.event.description);
    _categoryController = TextEditingController(text: widget.event.category);
    _locationController = TextEditingController(text: widget.event.location);
    _capacityController =
        TextEditingController(text: widget.event.capacity.toString());
    _eventDate = widget.event.eventDate.toLocal();
    _eventEndDate = (widget.event.eventEndDate ??
            widget.event.eventDate.add(const Duration(hours: 1)))
        .toLocal();
    _registrationDeadline = widget.event.registrationDeadline.toLocal();
    _isPrivate = widget.event.isPrivate;
    _allowWaitlist = widget.event.allowWaitlist;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _categoryController.dispose();
    _locationController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() ||
        _eventDate == null ||
        _eventEndDate == null ||
        _registrationDeadline == null) {
      AnimatedToast.show(
        context,
        message: 'Please fill all fields and select event times.',
        isError: true,
      );
      return;
    }

    if (_registrationDeadline!.isAfter(_eventDate!)) {
      AnimatedToast.show(
        context,
        message: 'Registration deadline cannot be after the event date.',
        isError: true,
      );
      return;
    }
    if (!_eventEndDate!.isAfter(_eventDate!)) {
      AnimatedToast.show(
        context,
        message: 'Event end time must be after the start time.',
        isError: true,
      );
      return;
    }

    final data = {
      'name': _nameController.text.trim(),
      'description': _descController.text.trim(),
      'category': _categoryController.text.trim(),
      'location': _locationController.text.trim(),
      'eventDate': _eventDate!.toUtc().toIso8601String(),
      'eventEndDate': _eventEndDate!.toUtc().toIso8601String(),
      'registrationDeadline': _registrationDeadline!.toUtc().toIso8601String(),
      'capacity': int.tryParse(_capacityController.text.trim()) ?? 0,
      'isPrivate': _isPrivate,
      'allowWaitlist': _allowWaitlist,
    };

    final success =
        await context.read<AdminProvider>().updateEvent(widget.event.id, data);

    if (!mounted) return;

    if (success) {
      context.pop();
    } else {
      final err =
          context.read<AdminProvider>().error ?? 'Failed to update event.';
      AnimatedToast.show(context, message: err, isError: true);
    }
  }

  Future<DateTime?> _pickDateTime(DateTime? current) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final candidate = current ?? today;
    final initialDate = candidate.isBefore(today) ? today : candidate;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? DateTime.now()),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  @override
  Widget build(BuildContext context) {
    final adminProvider = context.watch<AdminProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Edit Event')),
      body: AmbientMeshBackground(
        intensity: 0.45,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 660),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      StaggeredEntrance(
                        index: 0,
                        child: GlassCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'EVENT DETAILS',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.5,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Event Name',
                                  prefixIcon: Icon(Icons.title_rounded),
                                ),
                                validator: Validators.requiredField,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _descController,
                                decoration: const InputDecoration(
                                  labelText: 'Description',
                                  alignLabelWithHint: true,
                                  prefixIcon: Icon(Icons.notes_rounded),
                                ),
                                maxLines: 3,
                                validator: Validators.requiredField,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _categoryController,
                                decoration: const InputDecoration(
                                  labelText: 'Category',
                                  prefixIcon: Icon(Icons.category_outlined),
                                ),
                                validator: Validators.requiredField,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _locationController,
                                decoration: const InputDecoration(
                                  labelText: 'Location / Venue',
                                  prefixIcon: Icon(Icons.location_on_outlined),
                                ),
                                validator: Validators.requiredField,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _capacityController,
                                decoration: const InputDecoration(
                                  labelText: 'Seat Capacity',
                                  prefixIcon: Icon(Icons.groups_outlined),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                validator: Validators.positiveInteger,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      StaggeredEntrance(
                        index: 1,
                        child: GlassCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SCHEDULE & DEADLINE',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.5,
                                  color: AppPalette.mint,
                                ),
                              ),
                              const SizedBox(height: 14),
                              _EditDateTile(
                                label: 'Start Date & Time',
                                icon: Icons.play_circle_outline_rounded,
                                accent: AppPalette.violet,
                                value: _eventDate,
                                onTap: () async {
                                  final v = await _pickDateTime(_eventDate);
                                  if (v != null && mounted) {
                                    setState(() => _eventDate = v);
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              _EditDateTile(
                                label: 'End Date & Time',
                                icon: Icons.stop_circle_outlined,
                                accent: AppPalette.mint,
                                value: _eventEndDate,
                                onTap: () async {
                                  final v = await _pickDateTime(_eventEndDate);
                                  if (v != null && mounted) {
                                    setState(() => _eventEndDate = v);
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              _EditDateTile(
                                label: 'Registration Deadline',
                                icon: Icons.timer_outlined,
                                accent: AppPalette.amber,
                                value: _registrationDeadline,
                                onTap: () async {
                                  final v =
                                      await _pickDateTime(_registrationDeadline);
                                  if (v != null && mounted) {
                                    setState(() => _registrationDeadline = v);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      StaggeredEntrance(
                        index: 2,
                        child: GlassCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          child: Column(
                            children: [
                              SwitchListTile(
                                title: const Text('Private Event (Invite Only)'),
                                subtitle: const Text(
                                  'Private events stay hidden from public discovery.',
                                ),
                                value: _isPrivate,
                                onChanged: (val) =>
                                    setState(() => _isPrivate = val),
                              ),
                              const Divider(indent: 14, endIndent: 14),
                              SwitchListTile(
                                title: const Text('Enable Smart Waitlist'),
                                subtitle: const Text(
                                  'Promote attendees in waitlist order when seats are released.',
                                ),
                                value: _allowWaitlist,
                                onChanged: (val) =>
                                    setState(() => _allowWaitlist = val),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      StaggeredEntrance(
                        index: 3,
                        child: GradientButton(
                          label: 'Save Changes',
                          icon: Icons.check_rounded,
                          isLoading: adminProvider.isLoading,
                          onPressed: _submit,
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
    );
  }
}

class _EditDateTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color accent;
  final DateTime? value;
  final VoidCallback onTap;

  const _EditDateTile({
    required this.label,
    required this.icon,
    required this.accent,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TactileScale(
      onTap: onTap,
      pressedScale: 0.985,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: value != null
                ? accent.withValues(alpha: 0.45)
                : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    value == null
                        ? 'Tap to select date & time'
                        : DateFormat('EEE, MMM d, y • h:mm a').format(value!),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
