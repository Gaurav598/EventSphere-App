import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/theme_provider.dart';
import 'package:frontend/core/validators.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/shared/widgets/animated_dialog.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _organizerCodeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isAdmin = false;
  bool _isPasswordVisible = false;

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.register(
      _nameController.text.trim(),
      _emailController.text.trim(),
      _passwordController.text.trim(),
      _isAdmin,
      organizerCode: _isAdmin ? _organizerCodeController.text.trim() : null,
    );

    if (!mounted) return;

    if (success) {
      await AnimatedDialog.show(
        context,
        title: 'You’re in!',
        message: 'Your EventSphere account is ready. Sign in to get started.',
        icon: Icons.check_circle_rounded,
        color: AppPalette.emerald,
      );
      if (mounted) context.go('/login');
    } else {
      AnimatedDialog.show(
        context,
        title: 'Signup Failed',
        message: authProvider.error ?? 'Signup failed',
        icon: Icons.error_outline_rounded,
        color: AppPalette.crimson,
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _organizerCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: AmbientMeshBackground(
        showArtwork: true,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 16,
                left: 16,
                child: GlassIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back to sign in',
                  onPressed: () => context.go('/login'),
                ),
              ),
              Positioned(
                top: 16,
                right: 16,
                child: GlassIconButton(
                  icon: themeProvider.isDarkMode
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  tooltip: 'Toggle theme',
                  onPressed: themeProvider.toggleTheme,
                ),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 56),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 450),
                    child: StaggeredEntrance(
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 32,
                        ),
                        borderRadius: 30,
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Center(
                                child: BrandLogoBadge(
                                  size: 56,
                                  borderRadius: 18,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'Join EventSphere',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Discover unforgettable events or host your own',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 24),
                              // Animated Segmented Role Switcher
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.05)
                                      : const Color(0xFFECEFF7),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: theme.colorScheme.outline,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _RoleSegment(
                                        label: 'Attendee',
                                        icon: Icons.confirmation_num_outlined,
                                        selected: !_isAdmin,
                                        onTap: () => setState(() => _isAdmin = false),
                                      ),
                                    ),
                                    Expanded(
                                      child: _RoleSegment(
                                        label: 'Organizer',
                                        icon: Icons.auto_awesome_rounded,
                                        selected: _isAdmin,
                                        onTap: () => setState(() => _isAdmin = true),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                              TextFormField(
                                controller: _nameController,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                  prefixIcon: Icon(Icons.person_outline_rounded),
                                ),
                                validator: Validators.requiredField,
                              ),
                              const SizedBox(height: 15),
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Email Address',
                                  prefixIcon: Icon(Icons.alternate_email_rounded),
                                ),
                                validator: Validators.email,
                              ),
                              const SizedBox(height: 15),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: !_isPasswordVisible,
                                textInputAction: _isAdmin
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _isPasswordVisible
                                          ? Icons.visibility_rounded
                                          : Icons.visibility_off_rounded,
                                    ),
                                    onPressed: () => setState(
                                      () => _isPasswordVisible = !_isPasswordVisible,
                                    ),
                                  ),
                                ),
                                validator: Validators.password,
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                child: _isAdmin
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 15),
                                        child: TextFormField(
                                          controller: _organizerCodeController,
                                          obscureText: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Organizer Invitation Code',
                                            hintText: 'Minimum 12 characters',
                                            prefixIcon: Icon(
                                              Icons.admin_panel_settings_outlined,
                                            ),
                                          ),
                                          validator: _isAdmin
                                              ? Validators.requiredField
                                              : null,
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              const SizedBox(height: 28),
                              GradientButton(
                                label: _isAdmin
                                    ? 'Create Organizer Account'
                                    : 'Create Account',
                                icon: Icons.arrow_forward_rounded,
                                isLoading: authProvider.isLoading,
                                onPressed: _signup,
                              ),
                              const SizedBox(height: 18),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Already have an account?',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  TextButton(
                                    onPressed: () => context.go('/login'),
                                    child: Text(
                                      'Sign in',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w700,
                                        color: theme.colorScheme.primary,
                                      ),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleSegment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleSegment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          gradient: selected
              ? const LinearGradient(
                  colors: [AppPalette.violet, AppPalette.violetDeep],
                )
              : null,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppPalette.violet.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
