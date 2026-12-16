// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/constants/app_config.dart';
import '../models/user_profile.dart';
import '../services/data_service.dart';
import '../services/pin_auth_service.dart';
import 'book_selection_screen.dart';

enum _PinFlowStep { loading, blocked, activate, setupPin, confirmPin, unlock }

/// Number-lock entry screen handling:
/// 1. Optional one-time **Organizer Secret** activation (blocks accidentally
///    shared APKs when `APP_ACTIVATION_HASH` is set at build time).
/// 2. First-time **Coordinator Name + 4-digit PIN** setup.
/// 3. Fast daily **4-digit PIN numpad** unlock.
class PinLockScreen extends StatefulWidget {
  final PinAuthService? pinAuthService;

  const PinLockScreen({super.key, this.pinAuthService});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  late final PinAuthService _pinAuth =
      widget.pinAuthService ?? PinAuthService();
  final DataService _dataService = DataService();
  final TextEditingController _activationController = TextEditingController();
  final TextEditingController _nameController = TextEditingController(
    text: AppConfig.demoUserName,
  );

  _PinFlowStep _step = _PinFlowStep.loading;
  String _enteredPin = '';
  String _firstSetupPin = '';
  String? _errorText;
  bool _isBusy = false;
  bool _obscureSecret = true;

  @override
  void initState() {
    super.initState();
    _initStateFlow();
  }

  Future<void> _initStateFlow() async {
    final blocked = await _pinAuth.isActivationBlocked();
    final activated = await _pinAuth.isActivated();
    final hasPin = await _pinAuth.hasPin();
    final existingProfile = await _dataService.getCurrentUserProfile();
    if (!mounted) return;

    if (existingProfile != null && existingProfile.name.trim().isNotEmpty) {
      _nameController.text = existingProfile.name;
    }

    setState(() {
      if (blocked) {
        _step = _PinFlowStep.blocked;
      } else if (!activated) {
        _step = _PinFlowStep.activate;
      } else if (!hasPin) {
        _step = _PinFlowStep.setupPin;
      } else {
        _step = _PinFlowStep.unlock;
      }
    });
  }

  @override
  void dispose() {
    _activationController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submitActivation() async {
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    final res = await _pinAuth.verifyActivationCode(_activationController.text);
    if (!mounted) return;
    if (res.success) {
      final hasPin = await _pinAuth.hasPin();
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _activationController.clear();
        _step = hasPin ? _PinFlowStep.unlock : _PinFlowStep.setupPin;
      });
    } else {
      setState(() {
        _isBusy = false;
        _errorText = res.error;
        if (res.blocked) {
          _activationController.clear();
          _step = _PinFlowStep.blocked;
        }
      });
    }
  }

  Future<void> _onDigitPressed(String digit) async {
    if (_isBusy || _enteredPin.length >= 4) return;
    setState(() {
      _enteredPin += digit;
      _errorText = null;
    });
    if (_enteredPin.length == 4) {
      await _handleFourDigits(_enteredPin);
    }
  }

  void _onBackspace() {
    if (_isBusy || _enteredPin.isEmpty) return;
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _errorText = null;
    });
  }

  void _onClear() {
    if (_isBusy) return;
    setState(() {
      _enteredPin = '';
      _errorText = null;
    });
  }

  Future<void> _handleFourDigits(String pin) async {
    if (_step == _PinFlowStep.setupPin) {
      setState(() {
        _firstSetupPin = pin;
        _enteredPin = '';
        _step = _PinFlowStep.confirmPin;
      });
      return;
    }

    if (_step == _PinFlowStep.confirmPin) {
      if (pin != _firstSetupPin) {
        setState(() {
          _enteredPin = '';
          _firstSetupPin = '';
          _step = _PinFlowStep.setupPin;
          _errorText = 'PINs did not match. Please try again.';
        });
        return;
      }
      setState(() => _isBusy = true);
      final err = await _pinAuth.setPin(pin);
      if (!mounted) return;
      if (err != null) {
        setState(() {
          _isBusy = false;
          _enteredPin = '';
          _errorText = err;
        });
        return;
      }
      await _enterApp();
      return;
    }

    if (_step == _PinFlowStep.unlock) {
      setState(() => _isBusy = true);
      final res = await _pinAuth.verifyPin(pin);
      if (!mounted) return;
      if (res.success) {
        await _enterApp();
      } else {
        setState(() {
          _isBusy = false;
          _enteredPin = '';
          _errorText = res.error;
        });
      }
    }
  }

  Future<void> _enterApp() async {
    var profile = await _dataService.getCurrentUserProfile();
    final chosenName = _nameController.text.trim().isEmpty
        ? AppConfig.demoUserName
        : _nameController.text.trim();
    if (profile == null) {
      profile = UserProfile(
        email: AppConfig.demoUserEmail,
        name: chosenName,
        passwordHash: 'pin-protected',
        createdAt: DateTime.now(),
      );
      await _dataService.setDemoUser(profile);
    } else if (_step == _PinFlowStep.confirmPin && profile.name != chosenName) {
      profile = UserProfile(
        email: profile.email,
        name: chosenName,
        passwordHash: profile.passwordHash,
        createdAt: profile.createdAt,
      );
      await _dataService.setDemoUser(profile);
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => BookSelectionScreen(userProfile: profile!),
      ),
    );
  }

  Widget _buildPinDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (index) {
        final filled = index < _enteredPin.length;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.symmetric(horizontal: 10),
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled
                ? Theme.of(context).colorScheme.primary
                : Colors.transparent,
            border: Border.all(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            ),
          ),
        );
      }),
    );
  }

  Widget _buildNumpad() {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final keyHeight = isTablet ? 64.0 : 58.0;

    Widget digitBtn(String d) {
      return Expanded(
        child: SizedBox(
          height: keyHeight,
          child: OutlinedButton(
            key: Key('pin_key_$d'),
            onPressed: _isBusy ? null : () => _onDigitPressed(d),
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: EdgeInsets.zero,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                d,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isTablet ? 290 : 256),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ]) ...[
              Row(
                children: [
                  digitBtn(row[0]),
                  const SizedBox(width: 10),
                  digitBtn(row[1]),
                  const SizedBox(width: 10),
                  digitBtn(row[2]),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: keyHeight,
                    child: TextButton(
                      key: const Key('pin_clear'),
                      onPressed: _isBusy ? null : _onClear,
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Clear', style: TextStyle(fontSize: 14)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                digitBtn('0'),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: keyHeight,
                    child: IconButton(
                      key: const Key('pin_backspace'),
                      onPressed: _isBusy ? null : _onBackspace,
                      icon: const Icon(Icons.backspace_outlined, size: 26),
                      tooltip: 'Backspace',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _PinFlowStep.loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final String heading;
    final String subtitle;
    switch (_step) {
      case _PinFlowStep.blocked:
        heading = 'Unable to launch app';
        subtitle =
            'This installation could not be verified. Please contact the organizer.';
      case _PinFlowStep.activate:
        heading = 'Activate Coordinator Access';
        subtitle =
            'Enter the one-time Organizer Secret to unlock this device.';
      case _PinFlowStep.setupPin:
        heading = 'Create 4-Digit PIN';
        subtitle = 'Set a quick 4-digit number lock for daily coordinator access.';
      case _PinFlowStep.confirmPin:
        heading = 'Confirm 4-Digit PIN';
        subtitle = 'Re-enter your 4-digit PIN to confirm.';
      case _PinFlowStep.unlock:
        heading = 'Enter 4-Digit PIN';
        subtitle = 'Unlock Parayanam Coordinator App';
      case _PinFlowStep.loading:
        heading = '';
        subtitle = '';
    }

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.primary,
              Theme.of(context).colorScheme.secondary,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          _step == _PinFlowStep.blocked
                              ? Icons.gpp_bad_outlined
                              : (_step == _PinFlowStep.activate
                                  ? Icons.verified_user_outlined
                                  : Icons.lock_outline),
                          size: 52,
                          color: _step == _PinFlowStep.blocked
                              ? Colors.red.shade700
                              : Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          heading,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        if (_step == _PinFlowStep.blocked) ...[
                          Container(
                            key: const Key('activation_blocked_banner'),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.red.shade300),
                            ),
                            child: Text(
                              'Access denied after multiple invalid activation attempts.',
                              style: TextStyle(
                                color: Colors.red.shade900,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ] else if (_step == _PinFlowStep.activate) ...[
                          TextField(
                            key: const Key('activation_code_field'),
                            controller: _activationController,
                            obscureText: _obscureSecret,
                            decoration: InputDecoration(
                              labelText: 'Organizer Secret',
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.vpn_key),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureSecret
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                onPressed: () => setState(
                                  () => _obscureSecret = !_obscureSecret,
                                ),
                              ),
                            ),
                            onSubmitted: (_) => _submitActivation(),
                          ),
                          if (_errorText != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _errorText!,
                              key: const Key('pin_error_text'),
                              style: TextStyle(
                                color: Colors.red.shade800,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          const SizedBox(height: 16),
                          ElevatedButton(
                            key: const Key('activate_app_button'),
                            onPressed: _isBusy ? null : _submitActivation,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              backgroundColor:
                                  Theme.of(context).colorScheme.primary,
                              foregroundColor: Colors.white,
                            ),
                            child: _isBusy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Activate Device',
                                    style: TextStyle(fontSize: 17),
                                  ),
                          ),
                        ] else ...[
                          if (_step == _PinFlowStep.setupPin) ...[
                            TextField(
                              key: const Key('coordinator_name_field'),
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Coordinator Name',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.person_outline),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          _buildPinDots(),
                          const SizedBox(height: 12),
                          if (_errorText != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                _errorText!,
                                key: const Key('pin_error_text'),
                                style: TextStyle(
                                  color: Colors.red.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          if (_isBusy)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else
                            _buildNumpad(),
                        ],
                      ],
                    ),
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
