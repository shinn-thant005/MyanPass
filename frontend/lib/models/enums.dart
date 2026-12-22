enum ViewMode {
  standard('STANDARD', 'ပုံမှန်'),
  profession('PROFESSION', 'အလုပ်အကိုင်'),
  city('CITY', 'လက်ရှိမြို့'),
  originCity('ORIGIN_CITY', 'ဇာတိ'),
  race('RACE', 'လူမျိုး'),
  nationality('NATIONALITY', 'နိုင်ငံသား'),
  religion('RELIGION', 'ဘာသာ');

  const ViewMode(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static ViewMode fromWire(String? value) {
    return ViewMode.values.firstWhere(
      (mode) => mode.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => ViewMode.standard,
    );
  }
}

enum AiStatus {
  localRuleEngine('LOCAL_RULE_ENGINE', 'စည်းမျဉ်းအခြေခံ အင်ဂျင်'),
  fastApiConnected('FASTAPI_AI_CONNECTED', 'AI စနစ် ချိတ်ဆက်ပြီး'),
  degraded('DEGRADED', 'အရန်စနစ်ဖြင့် လုပ်ဆောင်နေသည်');

  const AiStatus(this.wireValue, this.badgeLabel);

  final String wireValue;
  final String badgeLabel;

  static AiStatus fromWire(String? value) {
    return AiStatus.values.firstWhere(
      (status) => status.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => AiStatus.localRuleEngine,
    );
  }
}

enum Severity {
  low('LOW', 'နိမ့်'),
  medium('MEDIUM', 'အလတ်'),
  high('HIGH', 'မြင့်'),
  critical('CRITICAL', 'အရေးကြီး');

  const Severity(this.wireValue, this.label);

  final String wireValue;
  final String label;

  int get rank {
    switch (this) {
      case Severity.low:
        return 1;
      case Severity.medium:
        return 2;
      case Severity.high:
        return 3;
      case Severity.critical:
        return 4;
    }
  }

  static Severity fromWire(String? value) {
    return Severity.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => Severity.low,
    );
  }
}

enum EdgeType {
  fatherOf('FATHER_OF', 'ဖခင်'),
  motherOf('MOTHER_OF', 'မိခင်'),
  spouseOf('SPOUSE_OF', 'အိမ်ထောင်ဖက်'),
  sameHousehold('SAME_HOUSEHOLD', 'တူညီအိမ်ထောင်စု'),
  crossHouseholdLink('CROSS_HOUSEHOLD_LINK', 'အိမ်ထောင်စုချင်းဆက်စပ်မှု'),
  formerSpouseOf('FORMER_SPOUSE_OF', 'ကွာရှင်းပြီး'),
  previousHouseholdLink('PREVIOUS_HOUSEHOLD_LINK', 'ယခင်အိမ်ထောင်စု');

  const EdgeType(this.wireValue, this.label);

  final String wireValue;
  final String label;

  bool get isHistorical =>
      this == EdgeType.formerSpouseOf || this == EdgeType.previousHouseholdLink;

  static EdgeType fromWire(String? value) {
    return EdgeType.values.firstWhere(
      (e) => e.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => EdgeType.sameHousehold,
    );
  }
}

enum RecordStatus {
  active('ACTIVE', ''),
  movedOut('MOVED_OUT', 'ပြောင်းရွှေ့ထွက်ခွာ'),
  deceased('DECEASED', 'ကွယ်လွန်');

  const RecordStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static RecordStatus fromWire(String? value) {
    return RecordStatus.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => RecordStatus.active,
    );
  }
}

enum LookupType {
  nrc('မှတ်ပုံတင်', 'ဥပမာ - 12/TaMaNa(N)142856'),
  serialNumber('အိမ်ထောင်စုအမှတ်စဉ်', 'ဥပမာ - HH-101');

  const LookupType(this.label, this.hint);

  final String label;
  final String hint;
}

enum RelationDirection {
  up('UP', 'မိဘများ'),
  down('DOWN', 'သားသမီးများ'),
  left('LEFT', 'အိမ်ထောင်ဖက် / မောင်နှမများ'),
  right('RIGHT', 'ဆက်စပ်အိမ်ထောင်စု'),
  all('ALL', 'ဆက်စပ်မှုအားလုံး');

  const RelationDirection(this.wireValue, this.tooltip);

  final String wireValue;
  final String tooltip;
}

enum RelationType {
  father('FATHER', 'ဖခင်'),
  mother('MOTHER', 'မိခင်'),
  spouse('SPOUSE', 'အိမ်ထောင်ဖက်');

  const RelationType(this.wireValue, this.label);

  final String wireValue;
  final String label;
}

enum CanvasDisplayMode {
  genogram('မိသားစုဇယား'),
  cards('ကတ်ပုံစံ');

  const CanvasDisplayMode(this.label);

  final String label;
}

enum AppSection {
  dashboard('ပင်မစာမျက်နှာ'),
  aiChat('AI ဖြင့် ဆွေမျိုးစဉ်ရှာဖွေခြင်း'),
  linkageGraph('ဆက်စပ်မှုပြဇယား'),
  crossCheck('တိုက်ဆိုင်စစ်ဆေးခြင်း'),
  history('စစ်ဆေးမှုမှတ်တမ်း');

  const AppSection(this.title);

  final String title;
}

enum HouseholdRecordStatus {
  active('ACTIVE', ''),
  movedOut('MOVED_OUT', 'ပြောင်းရွှေ့ထွက်ခွာ'),
  archived('ARCHIVED', 'သိမ်းဆည်းထားသည်');

  const HouseholdRecordStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static HouseholdRecordStatus fromWire(String? value) {
    return HouseholdRecordStatus.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => HouseholdRecordStatus.active,
    );
  }
}

enum MaritalStatusFilter {
  current('CURRENT', 'အိမ်ထောင်ရှိ'),
  divorced('DIVORCED', 'ကွာရှင်းပြီး'),
  widowed('WIDOWED', 'မုဆိုးဖို/မုဆိုးမ');

  const MaritalStatusFilter(this.wireValue, this.label);

  final String wireValue;
  final String label;
}

enum MembershipStatusFilter {
  current('CURRENT', 'လက်ရှိ အိမ်ထောင်စုဝင်'),
  previous('PREVIOUS', 'ယခင် အိမ်ထောင်စုဝင်');

  const MembershipStatusFilter(this.wireValue, this.label);

  final String wireValue;
  final String label;
}

enum VerificationStatus {
  completed('COMPLETED', 'ပြီးစီး'),
  degraded('DEGRADED', 'အရန်စနစ်'),
  failed('FAILED', 'မအောင်မြင်');

  const VerificationStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static VerificationStatus fromWire(String? value) {
    return VerificationStatus.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => VerificationStatus.completed,
    );
  }
}
