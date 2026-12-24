/// 「先说说，你擅长干什么」：
/// - 卡片上只摆用户听得懂的岗位名，不出现「技能」「行业」；限选 1~3 个；
/// - 默认展开前几个常见岗位，其余收在「更多岗位」里。
/// 后台仍按「行业 · 岗位」存（SkillExperience）。
///
/// 来源：原设计稿/src/demo/jobPick.ts
library;

import 'skill_experience.dart';

/// 卡片上显示、也作为记录里的岗位名。
class Job {
  const Job({
    required this.label,
    required this.industry,
    required this.skill,
    this.online = false,
  });

  final String label;
  final String industry;
  final String skill;

  /// 线上就能做、不用到店。
  final bool online;
}

/// 默认摆出来的常见岗位数，其余收在「更多岗位」里。
const int commonJobs = 5;

const List<Job> jobs = [
  Job(label: '3C 服务顾问', industry: '3C 数码', skill: '数码导购'),
  Job(label: '餐厅服务员', industry: '餐饮服务', skill: '餐厅服务'),
  Job(label: '餐饮勤杂工', industry: '餐饮服务', skill: '餐厅服务'),
  Job(label: '后厨帮工', industry: '餐饮服务', skill: '后厨帮厨'),
  Job(label: '数据标注师', industry: '数字服务', skill: '数据标注', online: true),
  Job(label: '酒店迎宾', industry: '餐饮服务', skill: '餐厅迎宾'),
  Job(label: '数码店导购', industry: '零售服务', skill: '门店导购'),
  Job(label: '活动布置', industry: '活动会务', skill: '活动协助'),
  Job(label: '线上客服', industry: '数字服务', skill: '在线客服', online: true),
  Job(label: '收银员', industry: '零售服务', skill: '收银服务'),
  Job(label: '酒店前台', industry: '酒店服务', skill: '酒店前台'),
  Job(label: '客房保洁', industry: '酒店服务', skill: '客房服务'),
  Job(label: '家政保洁', industry: '家政服务', skill: '家庭保洁'),
  Job(label: '仓库分拣', industry: '仓储物流', skill: '仓库分拣'),
  Job(label: '搬运装卸', industry: '搬运装卸', skill: '搬运服务'),
  Job(label: '洗碗工', industry: '餐饮服务', skill: '后厨帮厨'),
  Job(label: '家电维修', industry: '设备维修', skill: '设备维护'),
  Job(label: '老人陪护', industry: '养老陪护', skill: '生活陪护'),
  Job(label: '美发助理', industry: '美容美发', skill: '美发助理'),
  Job(label: '宠物照护', industry: '宠物服务', skill: '宠物照护'),
  Job(label: '洗车', industry: '汽车服务', skill: '汽车清洗'),
  Job(label: '电脑维修', industry: '3C 数码', skill: '电脑维护'),
  Job(label: '婚礼布置', industry: '婚庆服务', skill: '婚礼执行'),
  Job(label: '平面设计', industry: '设计创作', skill: '平面设计', online: true),
  Job(label: '摄影摄像', industry: '设计创作', skill: '摄影摄像'),
];

/// 老记录的岗位名，认回词库里的岗位。
const Map<String, String> _legacyJobLabels = {
  '医疗标注师': '数据标注师',
  '数据标注': '数据标注师',
  '数据打标': '数据标注师',
  '迎宾': '酒店迎宾',
  '商场导购': '数码店导购',
  '数码导购': '数码店导购',
};

/// 按技能经验找岗位：先按显示名，再按词库技能名（排除「洗碗工」的同名技能）。
Job? jobOf(SkillExperience entry) {
  if (entry.custom) return null;
  final label = _legacyJobLabels[entry.skill] ?? entry.skill;
  for (final job in jobs) {
    if (job.label == label) return job;
  }
  for (final job in jobs) {
    if (job.skill == entry.skill && job.label != '洗碗工') return job;
  }
  return null;
}

/// 选好岗位后按「行业 · 岗位」存；专长和经验时长这一步不采集。
SkillExperience jobEntry(Job job) =>
    SkillExperience(industry: job.industry, skill: job.label);

/// 老技能名 → 技能经验；不在词库里时按原话保留。
SkillExperience entryForSkill(String skill) {
  final job = jobOf(SkillExperience(industry: '', skill: skill));
  return job != null
      ? jobEntry(job)
      : SkillExperience(industry: '', skill: skill, custom: true);
}
