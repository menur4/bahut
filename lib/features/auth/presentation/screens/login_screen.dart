import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/demo/demo_data.dart';
import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../providers/auth_provider.dart';

/// Écran de connexion École Directe
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    await ref.read(authStateProvider.notifier).login(
          _usernameController.text.trim(),
          _passwordController.text,
        );

    // La navigation est gérée automatiquement par le router
    // qui redirige vers biometric, children ou dashboard selon l'état
  }

  void _fillDemo() {
    setState(() {
      _usernameController.text = DemoCredentials.username;
      _passwordController.text = DemoCredentials.password;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final authState = ref.watch(authStateProvider);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.backgroundGradient,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Icône de l'app
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 64,
                      height: 64,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: palette.textPrimary.withValues(alpha: 0.10),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/IconeBahut-512.png',
                        fit: BoxFit.cover,
                        semanticLabel: 'Bahut',
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Titre
                  Text(
                    'Bon retour 👋',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Connectez-vous avec votre compte École Directe pour retrouver notes, devoirs et emploi du temps.',
                    style: TextStyle(
                      fontSize: 16,
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Compte de démonstration
                  _DemoCard(palette: palette, onTry: _fillDemo),
                  const SizedBox(height: 24),

                  // Identifiant
                  _FieldLabel('Identifiant', palette: palette),
                  TextFormField(
                    controller: _usernameController,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    autocorrect: false,
                    onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                    style: _inputStyle(palette),
                    decoration: InputDecoration(
                      hintText: 'Votre identifiant École Directe',
                      prefixIcon: Icon(Icons.person_outline_rounded,
                          color: palette.textTertiary),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Veuillez entrer votre identifiant';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),

                  // Mot de passe
                  _FieldLabel('Mot de passe', palette: palette),
                  TextFormField(
                    controller: _passwordController,
                    focusNode: _passwordFocus,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _login(),
                    style: _inputStyle(palette),
                    decoration: InputDecoration(
                      hintText: 'Votre mot de passe',
                      prefixIcon: Icon(Icons.lock_outline_rounded,
                          color: palette.textTertiary),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Afficher le mot de passe'
                            : 'Masquer le mot de passe',
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: palette.textTertiary,
                        ),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Veuillez entrer votre mot de passe';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Message d'erreur
                  if (authState.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded,
                              color: palette.error, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              authState.errorMessage!,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: palette.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Bouton de connexion
                  _LoginButton(
                    palette: palette,
                    loading: authState.isLoading,
                    onPressed: _login,
                  ),

                  // Confidentialité (mobile : appels directs à École Directe)
                  if (!kIsWeb) ...[
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(Icons.shield_outlined,
                              size: 16, color: palette.textTertiary),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Vos identifiants sont chiffrés sur ce téléphone et ne sont envoyés qu\'à École Directe.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.textTertiary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _inputStyle(AppColorPalette palette) => TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w500,
        color: palette.textPrimary,
      );
}

/// Libellé au-dessus d'un champ
class _FieldLabel extends StatelessWidget {
  final String text;
  final AppColorPalette palette;

  const _FieldLabel(this.text, {required this.palette});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

/// Encart « Compte de démonstration — Essayer »
class _DemoCard extends StatelessWidget {
  final AppColorPalette palette;
  final VoidCallback onTry;

  const _DemoCard({required this.palette, required this.onTry});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(kSoftRadius),
      child: InkWell(
        onTap: onTry,
        borderRadius: BorderRadius.circular(kSoftRadius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Compte de démonstration',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Découvrez l\'app avec des données fictives',
                      style: TextStyle(
                        fontSize: 14,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Essayer',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: palette.primaryDark,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.primaryDark),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton pilule « Se connecter → »
class _LoginButton extends StatelessWidget {
  final AppColorPalette palette;
  final bool loading;
  final VoidCallback onPressed;

  const _LoginButton({
    required this.palette,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.30),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SizedBox(
        height: 60,
        child: ElevatedButton(
          onPressed: loading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: palette.primary,
            foregroundColor: palette.textInverse,
            disabledBackgroundColor: palette.primary.withValues(alpha: 0.7),
            shape: const StadiumBorder(),
          ),
          child: loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: palette.textInverse,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Se connecter',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.textInverse.withValues(alpha: 0.22),
                      ),
                      child: Icon(Icons.arrow_forward_rounded,
                          size: 20, color: palette.textInverse),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
