import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/events/providers/event_provider.dart';
import 'package:frontend/features/tickets/providers/ticket_provider.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;

  @override
  void initState() {
    super.initState();
    final authProvider = context.read<AuthProvider>();
    _nameController.text = authProvider.user?.name ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState!.validate()) {
      final authProvider = context.read<AuthProvider>();

      final String? newName =
          _nameController.text != authProvider.user?.name ? _nameController.text : null;

      final String? currentPw = _currentPasswordController.text.isNotEmpty
          ? _currentPasswordController.text
          : null;

      final String? newPw = _newPasswordController.text.isNotEmpty
          ? _newPasswordController.text
          : null;

      if (newName == null && newPw == null) {
        AnimatedToast.show(context, message: 'No changes made.', isError: true);
        return;
      }

      final success = await authProvider.updateProfile(newName, currentPw, newPw);

      if (!mounted) return;
      if (success) {
        AnimatedToast.show(
          context,
          message: 'Profile updated successfully!',
          isError: false,
        );
        Navigator.of(context).pop();
      } else {
        AnimatedToast.show(
          context,
          message: authProvider.error ?? 'Failed to update profile',
          isError: true,
        );
      }
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final passwordController = TextEditingController();
    final enteredPassword = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account Permanently'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will permanently delete your account, cancel active registrations/passes, and remove any events you host. Enter your current password to confirm.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Current Password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.crimson,
              foregroundColor: Colors.white,
            ),
            onPressed: () =>
                Navigator.of(ctx).pop(passwordController.text.trim()),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    );
    passwordController.dispose();

    if (enteredPassword == null || enteredPassword.isEmpty || !mounted) return;
    final authProvider = context.read<AuthProvider>();
    final ticketProvider = context.read<TicketProvider>();
    final eventProvider = context.read<EventProvider>();
    final ok = await authProvider.deleteAccount(enteredPassword);
    if (!mounted) return;
    if (ok) {
      ticketProvider.clear();
      eventProvider.clearPrivateCodes();
      AnimatedToast.show(
        context,
        message: 'Account deleted permanently.',
        isError: false,
      );
      context.go('/login');
    } else {
      AnimatedToast.show(
        context,
        message: authProvider.error ?? 'Failed to delete account',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;
    final theme = Theme.of(context);
    final initial = (user?.name.isNotEmpty ?? false)
        ? user!.name.substring(0, 1).toUpperCase()
        : 'U';

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Profile & Security'),
      ),
      body: AmbientMeshBackground(
        intensity: 0.55,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      StaggeredEntrance(
                        index: 0,
                        child: GlassCard(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Container(
                                width: 88,
                                height: 88,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [AppPalette.violet, AppPalette.mint],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppPalette.violet.withValues(alpha: 0.35),
                                      blurRadius: 24,
                                    ),
                                  ],
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: theme.colorScheme.surface,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    initial,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                user?.name ?? 'User',
                                style: theme.textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                user?.email ?? '',
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              StatusPill(
                                label: authProvider.isAdmin ? 'ORGANIZER' : 'ATTENDEE',
                                color: authProvider.isAdmin
                                    ? AppPalette.violet
                                    : AppPalette.mint,
                                icon: authProvider.isAdmin
                                    ? Icons.auto_awesome_rounded
                                    : Icons.confirmation_num_rounded,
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
                                'IDENTITY',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                  prefixIcon: Icon(Icons.person_outline_rounded),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your name';
                                  }
                                  return null;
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
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SECURITY (OPTIONAL)',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: AppPalette.mint,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _currentPasswordController,
                                obscureText: _obscureCurrent,
                                decoration: InputDecoration(
                                  labelText: 'Current Password',
                                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscureCurrent
                                          ? Icons.visibility_rounded
                                          : Icons.visibility_off_rounded,
                                    ),
                                    onPressed: () => setState(
                                      () => _obscureCurrent = !_obscureCurrent,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (_newPasswordController.text.isNotEmpty &&
                                      (value == null || value.isEmpty)) {
                                    return 'Required to change password';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _newPasswordController,
                                obscureText: _obscureNew,
                                decoration: InputDecoration(
                                  labelText: 'New Password',
                                  prefixIcon: const Icon(Icons.lock_reset_rounded),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscureNew
                                          ? Icons.visibility_rounded
                                          : Icons.visibility_off_rounded,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscureNew = !_obscureNew),
                                  ),
                                ),
                                validator: (value) {
                                  if (_currentPasswordController.text.isNotEmpty &&
                                      (value == null || value.isEmpty)) {
                                    return 'Required if current password is provided';
                                  }
                                  if (value != null &&
                                      value.isNotEmpty &&
                                      value.length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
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
                          isLoading: authProvider.isLoading,
                          onPressed: _submit,
                        ),
                      ),
                      const SizedBox(height: 22),
                      StaggeredEntrance(
                        index: 4,
                        child: GlassCard(
                          padding: const EdgeInsets.all(20),
                          border: Border.all(
                            color: AppPalette.crimson.withValues(alpha: 0.35),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DANGER ZONE',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: AppPalette.crimson,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                authProvider.isAdmin
                                    ? 'Permanently delete your organizer account, hosted events, and all associated passes.'
                                    : 'Permanently delete your account, active registrations, and issued QR passes.',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppPalette.crimson,
                                    side: BorderSide(
                                      color: AppPalette.crimson
                                          .withValues(alpha: 0.55),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.delete_forever_rounded,
                                  ),
                                  label: const Text('Delete Account'),
                                  onPressed: authProvider.isLoading
                                      ? null
                                      : _confirmDeleteAccount,
                                ),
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
        ),
      ),
    );
  }
}
