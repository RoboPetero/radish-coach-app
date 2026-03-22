import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:radish_coach_app/services/local_profile_service.dart';

class InitialProfileSetupPage extends StatefulWidget {
  const InitialProfileSetupPage({super.key});

  @override
  State<InitialProfileSetupPage> createState() =>
      _InitialProfileSetupPageState();
}

class _InitialProfileSetupPageState extends State<InitialProfileSetupPage> {
  static const int _stepCount = 3;
  static const Color _primaryColor = Color(0xFF4C66FD);
  static const Color _secondaryColor = Color(0xFF724AFB);

  late final PageController _pageController;

  int _currentStep = 0;
  bool _isReady = false;
  String _gender = LocalProfileService.genderOptions.first;
  int _weightKg = 60;
  final Set<String> _injuries = <String>{};

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _loadProfile();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final LocalProfileData profile = await LocalProfileService.load();
    if (!mounted) {
      return;
    }
    setState(() {
      _gender = profile.gender;
      _weightKg = profile.weightKg;
      _injuries
        ..clear()
        ..addAll(profile.injuries);
      _isReady = true;
    });
  }

  Future<void> _goToStep(int step) async {
    if (!_pageController.hasClients) {
      return;
    }
    await _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _handleBack() async {
    if (_currentStep == 0) {
      return;
    }
    await _goToStep(_currentStep - 1);
  }

  Future<void> _handlePrimaryAction() async {
    if (_currentStep < _stepCount - 1) {
      await _goToStep(_currentStep + 1);
      return;
    }

    await LocalProfileService.save(
      LocalProfileData.defaults().copyWith(
        gender: _gender,
        weightKg: _weightKg,
        injuries: _injuries.toList(),
      ),
    );
    await LocalProfileService.markInitialSetupSeen();
    if (mounted) {
      Get.back(result: true);
    }
  }

  Future<void> _handleSkip() async {
    await LocalProfileService.markInitialSetupSeen();
    if (mounted) {
      Get.back(result: false);
    }
  }

  Widget _buildPickerStep({
    required String title,
    required String subtitle,
    required List<String> options,
    required int selectedIndex,
    required ValueChanged<int> onSelectedItemChanged,
  }) {
    final int safeIndex = selectedIndex < 0
        ? 0
        : (selectedIndex >= options.length
            ? options.length - 1
            : selectedIndex);
    return _WheelPickerCard(
      key: ValueKey<String>(title),
      title: title,
      subtitle: subtitle,
      options: options,
      initialIndex: safeIndex,
      onSelectedItemChanged: onSelectedItemChanged,
    );
  }

  Widget _buildInjuryStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const Text(
            '有哪些关节伤病情况？',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            '可多选，如无伤病可直接完成，后续也能在“我的-设置”里修改。',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: ListView.separated(
                itemCount: LocalProfileService.injuryOptions.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: Color(0xFFF0F0F0)),
                itemBuilder: (BuildContext context, int index) {
                  final String injury =
                      LocalProfileService.injuryOptions[index];
                  final bool isSelected = _injuries.contains(injury);
                  return CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      setState(() {
                        if (isSelected) {
                          _injuries.remove(injury);
                        } else {
                          _injuries.add(injury);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFF2F6FF)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              injury,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: const Color(0xFF1F2937),
                              ),
                            ),
                          ),
                          Icon(
                            isSelected
                                ? CupertinoIcons.check_mark_circled_solid
                                : CupertinoIcons.circle,
                            color: isSelected
                                ? _primaryColor
                                : const Color(0xFFC7CDD7),
                            size: 24,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent(int step) {
    switch (step) {
      case 0:
        return _buildPickerStep(
          title: '你的性别是？',
          subtitle: '这会影响后续训练建议和热量估算。',
          options: LocalProfileService.genderOptions,
          selectedIndex: LocalProfileService.genderOptions.indexOf(_gender),
          onSelectedItemChanged: (int index) {
            setState(() {
              _gender = LocalProfileService.genderOptions[index];
            });
          },
        );
      case 1:
        return _buildPickerStep(
          title: '你的体重是？',
          subtitle: '单位为千克（kg）。',
          options:
              List<String>.generate(171, (int index) => '${index + 30} kg'),
          selectedIndex: _weightKg - 30,
          onSelectedItemChanged: (int index) {
            setState(() {
              _weightKg = index + 30;
            });
          },
        );
      case 2:
        return _buildInjuryStep();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8FC),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFFE7F2FF),
                Color(0xFFF7F1FF),
                Color(0xFFFFFFFF),
              ],
            ),
          ),
          child: SafeArea(
            child: !_isReady
                ? const Center(child: CupertinoActivityIndicator(radius: 14))
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Row(
                          children: [
                            CupertinoButton(
                              padding: const EdgeInsets.all(8),
                              onPressed: _currentStep == 0 ? null : _handleBack,
                              child: Icon(
                                CupertinoIcons.back,
                                color: _currentStep == 0
                                    ? Colors.transparent
                                    : const Color(0xFF1F2937),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${_currentStep + 1}/$_stepCount',
                              style: const TextStyle(
                                fontSize: 15,
                                color: Color(0xFF6B7280),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            const SizedBox(width: 44),
                          ],
                        ),
                      ),
                      Expanded(
                        child: PageView(
                          controller: _pageController,
                          physics: const NeverScrollableScrollPhysics(),
                          onPageChanged: (int index) {
                            setState(() {
                              _currentStep = index;
                            });
                          },
                          children: List<Widget>.generate(
                            _stepCount,
                            (int index) => _buildStepContent(index),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        child: Column(
                          children: [
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: <Color>[
                                      _primaryColor,
                                      _secondaryColor,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x334C66FD),
                                      blurRadius: 18,
                                      offset: Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: CupertinoButton(
                                  borderRadius: BorderRadius.circular(18),
                                  padding: EdgeInsets.zero,
                                  onPressed: _handlePrimaryAction,
                                  child: Text(
                                    _currentStep == _stepCount - 1
                                        ? '完成'
                                        : '下一步',
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: List<Widget>.generate(_stepCount,
                                  (int index) {
                                final bool isActive = index <= _currentStep;
                                return Expanded(
                                  child: Container(
                                    margin: EdgeInsets.only(
                                      right: index == _stepCount - 1 ? 0 : 8,
                                    ),
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? _primaryColor
                                          : const Color(0xFFE3E8F2),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: CupertinoButton(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                padding: EdgeInsets.zero,
                                onPressed: _handleSkip,
                                child: const Text(
                                  '信息后补，直接开练',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF4C66FD),
                                  ),
                                ),
                              ),
                            ),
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
}

class _WheelPickerCard extends StatefulWidget {
  const _WheelPickerCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.options,
    required this.initialIndex,
    required this.onSelectedItemChanged,
  });

  final String title;
  final String subtitle;
  final List<String> options;
  final int initialIndex;
  final ValueChanged<int> onSelectedItemChanged;

  @override
  State<_WheelPickerCard> createState() => _WheelPickerCardState();
}

class _WheelPickerCardState extends State<_WheelPickerCard> {
  late final FixedExtentScrollController _scrollController;
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _scrollController =
        FixedExtentScrollController(initialItem: _selectedIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onSelectedItemChanged(_selectedIndex);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Text(
            widget.title,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.subtitle,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 28),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 18),
                  Text(
                    widget.options[_selectedIndex],
                    style: const TextStyle(
                      fontSize: 18,
                      color: Color(0xFF4C66FD),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: Color(0xFFF0F0F0)),
                  Expanded(
                    child: CupertinoPicker(
                      itemExtent: 46,
                      useMagnifier: true,
                      magnification: 1.08,
                      squeeze: 1.1,
                      scrollController: _scrollController,
                      selectionOverlay: Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: Color(0xFFD8DEE8),
                              width: 1,
                            ),
                            bottom: BorderSide(
                              color: Color(0xFFD8DEE8),
                              width: 1,
                            ),
                          ),
                        ),
                      ),
                      onSelectedItemChanged: (int index) {
                        setState(() {
                          _selectedIndex = index;
                        });
                        widget.onSelectedItemChanged(index);
                      },
                      children: widget.options.map((String option) {
                        final bool isSelected =
                            option == widget.options[_selectedIndex];
                        return Center(
                          child: Text(
                            option,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isSelected
                                  ? _InitialProfileSetupPageState._primaryColor
                                  : const Color(0xFF1F2937),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
