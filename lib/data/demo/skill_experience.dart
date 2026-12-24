/// 技能采集演示词库；自填内容按原文保存，不代表已核验。
///
/// 来源：原设计稿/src/demo/skillExperience.ts
library;

class SkillExperience {
  const SkillExperience({
    required this.industry,
    required this.skill,
    this.specialties = const [],
    this.period = '',
    this.custom = false,
  });

  final String industry;
  final String skill;
  final List<String> specialties;
  final String period;

  /// 自述名称未经技能池归类，读取时保留原名。
  final bool custom;

  SkillExperience copyWith({
    String? industry,
    String? skill,
    List<String>? specialties,
    String? period,
    bool? custom,
  }) => SkillExperience(
    industry: industry ?? this.industry,
    skill: skill ?? this.skill,
    specialties: specialties ?? this.specialties,
    period: period ?? this.period,
    custom: custom ?? this.custom,
  );
}
