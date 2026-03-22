class CozeRealtimeVoiceOption {
  const CozeRealtimeVoiceOption({
    required this.voiceId,
    required this.name,
  });

  final String voiceId;
  final String name;
}

class CozeRealtimeVoiceConfig {
  const CozeRealtimeVoiceConfig._();

  static const String sharedPreferenceKey = 'coze_realtime_voice_id';
  static const String defaultVoiceId = '7426720361732947977';

  static const List<CozeRealtimeVoiceOption> voiceOptions =
      <CozeRealtimeVoiceOption>[
    CozeRealtimeVoiceOption(
      voiceId: '7426720361732915209',
      name: '湾区大叔',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7426720361732947977',
      name: '广州德哥',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7426720361733160969',
      name: '高冷御姐',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7426720361733193737',
      name: '阳光青年',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7426720361733210121',
      name: '傲娇霸总',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7468512265134899251',
      name: '知性女声',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7468512265134915635',
      name: '清新女声',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7468512265151528987',
      name: '磁性解说男声',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7468512265151725595',
      name: '霸气青叔',
    ),
    CozeRealtimeVoiceOption(
      voiceId: '7481299960424562742',
      name: '灿灿 2.0(小模型)',
    ),
  ];

  static String normalizeVoiceId(String? rawVoiceId) {
    final String normalized = (rawVoiceId ?? '').trim();
    if (normalized.isEmpty) {
      return defaultVoiceId;
    }
    for (final CozeRealtimeVoiceOption option in voiceOptions) {
      if (option.voiceId == normalized) {
        return normalized;
      }
    }
    return defaultVoiceId;
  }
}
